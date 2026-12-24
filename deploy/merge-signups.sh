#!/usr/bin/env bash
# Ajoute à la liste d'attente les inscriptions d'une autre liste, sans doublon :
#   merge-signups.sh <liste-à-ajouter.csv> <liste.csv>
# Relançable : une adresse déjà présente n'est jamais ajoutée ni changée.
set -euo pipefail

FROM="${1:?Usage : merge-signups.sh <liste-à-ajouter.csv> <liste.csv>}"
INTO="${2:?Usage : merge-signups.sh <liste-à-ajouter.csv> <liste.csv>}"

if [[ ! -s "$INTO" ]]; then
  printf 'date,email,langue\r\n' > "$INTO"
elif [[ -n "$(tail -c 1 "$INTO")" ]]; then
  printf '\r\n' >> "$INTO"
fi

NEW="$(mktemp)"
trap 'rm -f "$NEW"' EXIT
awk -F, 'NR == FNR { seen[$2] = 1; next } NF >= 3 && $2 ~ /@/ && !($2 in seen) { seen[$2] = 1; print }' \
  "$INTO" "$FROM" > "$NEW"
cat "$NEW" >> "$INTO"
echo "✓ $(grep -c '@' "$NEW" || true) inscription(s) ajoutée(s), $(grep -c '@' "$INTO" || true) au total"
