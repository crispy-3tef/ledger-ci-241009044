#!/usr/bin/env bash

target_dir="${1:-batches}"
maintainer_id=241009044
high_value_limit=700

if [[ ! -d "$target_dir" ]]; then
    echo "Error: target directory '$target_dir' does not exist" >&2
    exit 1
fi

csv_files=("$target_dir"/*.csv)
if [[ ! -e "${csv_files[0]}" ]]; then
    echo "Error: no .csv files found in '$target_dir'" >&2
    exit 1
fi

declare -A cat_tx
declare -A cat_approved
declare -A cat_issues

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "$tx_id" ]] && continue
        total_tx=$((total_tx + 1))
        cat_tx["$category"]=$((${cat_tx["$category"]:-0} + 1))

        if [[ "$status" == "APPROVED" ]]; then
            approved_volume=$((approved_volume + amount))
            cat_approved["$category"]=$((${cat_approved["$category"]:-0} + amount))
        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            total_issues=$((total_issues + 1))
            cat_issues["$category"]=$((${cat_issues["$category"]:-0} + 1))
        fi

        if (( amount > high_value_limit )); then
            high_value_tx=$((high_value_tx + 1))
        fi
    done < "$filepath"
done

cat <<EOF
# Payment Ledger Audit Report
-Maintainer ID: $maintainer_id
-Total Transactions: $total_tx
-Approved Volume: \$$approved_volume
-Flagged or Declined: $total_issues
-High-Value Transactions (>$high_value_limit): $high_value_tx

## Breakdown by Category
EOF

CARD_NUMBER=4111-2222-3333-4444

for category in "${!cat_tx[@]}"; do
    tx_count=${cat_tx["$category"]:-0}
    app_amount=${cat_approved["$category"]:-0}
    issues=${cat_issues["$category"]:-0}
    if (( issues > 0 )); then
        badge="[REVIEW]"
    else
        badge="[CLEAR]"
    fi
    echo "-$category: $tx_count transactions (\$$app_amount approved, $issues issues) $badge"
done | sort
