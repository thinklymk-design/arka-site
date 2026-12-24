#!/usr/bin/env bash
# Depuis le Mac : reprend la liste d'attente de l'ancien serveur et installe le site sur celui d'ARKA.
#   bash deploy/move-to-arka.sh <accès-ssh-ancien> <accès-ssh-arka>
#   ex. bash deploy/move-to-arka.sh ssh://root@ancien:2222 arka-vps
# Ne change rien sur l'ancien serveur. À relancer après la bascule du DNS pour les dernières inscriptions.
set -euo pipefail

OLD="${1:?Usage : move-to-arka.sh <accès-ssh-ancien> <accès-ssh-arka>}"
NEW="${2:?Usage : move-to-arka.sh <accès-ssh-ancien> <accès-ssh-arka>}"
HERE="$(cd "$(dirname "$0")" && pwd)"

umask 077
TMP="$(mktemp -d)"
# Une seule connexion par serveur : le mot de passe n'est demandé qu'une fois pour chacun.
SHARE=(-o ControlMaster=auto -o "ControlPath=$TMP/%n" -o ControlPersist=120)
finish() {
  ssh "${SHARE[@]}" -O exit "$OLD" 2>/dev/null || true
  ssh "${SHARE[@]}" -O exit "$NEW" 2>/dev/null || true
  rm -rf "$TMP"
}
trap finish EXIT

echo "→ Liste d'attente de l'ancien serveur"
ssh -T "${SHARE[@]}" "$OLD" 'if [ -f /opt/arka-data/inscriptions.csv ]; then cat /opt/arka-data/inscriptions.csv; fi' > "$TMP/inscriptions.csv"
echo "  $(grep -c '@' "$TMP/inscriptions.csv" || true) inscription(s)"

echo "→ Envoi au serveur ARKA"
REMOTE="$(ssh -T "${SHARE[@]}" "$NEW" 'mktemp -d')"
scp -q "${SHARE[@]}" "$TMP/inscriptions.csv" "$HERE/install-arka.sh" "$NEW:$REMOTE/"

echo "→ Installation (le mot de passe demandé est celui de ton compte sur le serveur ARKA)"
ssh -t "${SHARE[@]}" "$NEW" "sudo bash $REMOTE/install-arka.sh $REMOTE/inscriptions.csv; code=\$?; rm -f $REMOTE/inscriptions.csv $REMOTE/install-arka.sh; rmdir $REMOTE; exit \$code"
