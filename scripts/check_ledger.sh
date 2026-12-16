#!/usr/bin/env bash

failures=0

check_structure() {
    local d
    for d in batches scripts tests/sample_batches; do
        if [[ ! -d "$d" ]]; then
            echo "Missing directory: $d" >&2
            failures=$((failures + 1))
        fi
    done
    if [[ ! -f tests/expected_output.txt ]]; then
        echo "Missing file: tests/expected_output.txt" >&2
        failures=$((failures + 1))
    fi
}

check_scripts() {
    local script first_line
    for script in scripts/*.sh; do
        [[ -e "$script" ]] || continue
        first_line=$(head -n 1 "$script")
        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "Invalid shebang in $script" >&2
            failures=$((failures + 1))
        fi
        if [[ ! -x "$script" ]]; then
            echo "Not executable: $script" >&2
            failures=$((failures + 1))
        fi
        if ! bash -n "$script"; then
            echo "Syntax error in $script" >&2
            failures=$((failures + 1))
        fi
    done
}

check_secrets() {
    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/ >&2; then
        echo "Secret detected in batches/ or scripts/" >&2
        failures=$((failures + 1))
    fi
}

check_batches() {
    local f tx_id category status amount extra
    for f in batches/*.csv; do
        [[ -e "$f" ]] || continue
        if [[ ! -s "$f" ]]; then
            echo "Empty CSV file: $f" >&2
            failures=$((failures + 1))
            continue
        fi
        while IFS=, read -r tx_id category status amount extra; do
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "Invalid columns in $f: $tx_id,$category,$status,$amount,$extra" >&2
                failures=$((failures + 1))
            fi
            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "Invalid status in $f: $status" >&2
                failures=$((failures + 1))
            fi
            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "Invalid amount in $f: $amount" >&2
                failures=$((failures + 1))
            fi
        done < "$f"
    done
}

check_functional_test() {
    if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "Functional test failed" >&2
        failures=$((failures + 1))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi

