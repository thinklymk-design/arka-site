#!/usr/bin/env bash
# Installe ou met à jour le site sur le serveur ARKA. Sur le serveur, avec sudo :
#   sudo bash install-arka.sh [liste-à-reprendre.csv]
# Relançable. Le HTTPS et l'adresse publique viennent du Caddy de l'app (dépôt arka, infra/prod).
set -euo pipefail

REPO="${ARKA_SITE_REPO:-https://github.com/thinklymk-design/arka-site.git}"
SRC="${ARKA_SITE_SRC:-/opt/arka-site-src}"
DATA="${ARKA_DATA:-/opt/arka-data}"
LIST="$DATA/inscriptions.csv"
OWNER="${ARKA_DATA_OWNER:-65534:65534}"

if [[ -d "$SRC/.git" ]]; then
  git -C "$SRC" pull --ff-only
else
  git clone --depth 1 "$REPO" "$SRC"
fi

mkdir -p "$DATA"
if [[ -n "${1:-}" ]]; then
  # Le service écrit dans la même liste : à l'arrêt, aucune inscription ne se perd pendant la reprise.
  docker stop arka-signup >/dev/null 2>&1 || true
  bash "$SRC/deploy/merge-signups.sh" "$1" "$LIST"
fi
chown -R "$OWNER" "$DATA"
chmod 700 "$DATA"

cd "$SRC/deploy"
if [[ ! -f .env ]]; then
  echo "ARKA_DOMAIN=${ARKA_DOMAIN:-arkawatch.com}" > .env
fi
export ARKA_DATA="$DATA"
docker compose -f docker-compose.arka.yml up -d
# nginx et le service lisent leurs réglages au démarrage seulement.
docker restart arka-site arka-signup >/dev/null

for _ in 1 2 3 4 5 6 7 8 9 10; do
  page="$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:3102/ || true)"
  # Le service n'accepte que des inscriptions : 404 à une simple lecture veut dire qu'il répond.
  list="$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:3103/ || true)"
  if [[ "$page" == 200 && "$list" == 404 ]]; then
    echo "✓ Le site et la liste d'attente tournent sur ce serveur"
    exit 0
  fi
  sleep 1
done
echo "Le site ne répond pas (page : $page, liste : $list). Voir : docker logs arka-site" >&2
exit 1
