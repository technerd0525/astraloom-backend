#!/usr/bin/env bash
# Runs on the VPS as deploy after CI uploads a release to
# /home/deploy/astraloom-api/releases/<sha>. Builds the API image, starts it
# on port 5000, and rolls back if /api/health does not succeed.
set -euo pipefail

SHA="${1:?usage: deploy.sh <release sha>}"
ROOT=/home/deploy/astraloom-api
REL="$ROOT/releases/$SHA"
ENV_FILE="$ROOT/.env"
KEEP=5

if [ ! -f "$ENV_FILE" ]; then
  echo "Missing $ENV_FILE" >&2
  echo "Copy deploy/env.production.example to that path and fill it in, then rerun the deploy." >&2
  exit 1
fi
if [ ! -f "$REL/deploy/compose.yml" ]; then
  echo "Release $SHA has no deploy/compose.yml" >&2
  exit 1
fi

PREV="$(cat "$ROOT/current" 2>/dev/null || true)"

start() {
  local sha="$1"
  local dir="$ROOT/releases/$sha"
  ASTRALOOM_ENV_FILE="$ENV_FILE" ASTRALOOM_SHA="$sha" \
    docker compose --env-file "$ENV_FILE" -p astraloom-api -f "$dir/deploy/compose.yml" up -d --build
}

healthy() {
  local i
  for i in $(seq 1 45); do
    if curl -fsS http://127.0.0.1:5000/api/health 2>/dev/null | grep -q '"status":"ok"'; then
      return 0
    fi
    sleep 2
  done
  return 1
}

logs() {
  local sha="$1"
  local dir="$ROOT/releases/$sha"
  ASTRALOOM_ENV_FILE="$ENV_FILE" ASTRALOOM_SHA="$sha" \
    docker compose --env-file "$ENV_FILE" -p astraloom-api -f "$dir/deploy/compose.yml" logs --tail 60 api >&2 || true
}

echo "==> Starting $SHA"
start "$SHA"
if ! healthy; then
  echo "!! $SHA is not healthy" >&2
  logs "$SHA"
  if [ -n "$PREV" ] && [ "$PREV" != "$SHA" ] && [ -f "$ROOT/releases/$PREV/deploy/compose.yml" ]; then
    echo "!! Rolling back to $PREV" >&2
    start "$PREV"
    if ! healthy; then
      echo "!! Rollback $PREV is not healthy either" >&2
      logs "$PREV"
      exit 1
    fi
    echo "==> Rolled back to $PREV"
    exit 1
  fi
  exit 1
fi

printf '%s\n' "$SHA" > "$ROOT/current"
echo "==> Removing old releases"
ls -1dt "$ROOT"/releases/*/ 2>/dev/null | tail -n +$((KEEP + 1)) | while read -r old; do
  base="$(basename "$old")"
  if [ "$base" != "$SHA" ] && [ "$base" != "$PREV" ]; then
    rm -rf "$old"
    docker image rm "astraloom-api:$base" >/dev/null 2>&1 || true
  fi
done
echo "==> Deployed $SHA"
