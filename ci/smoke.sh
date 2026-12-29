#!/usr/bin/env bash
set -euo pipefail
app=$1
image="local/$app:$2"
port=3000
options=()
container=
database=
network=
cleanup() {
  if [[ -n "$container" ]]; then docker rm -f "$container" >/dev/null || true; fi
  if [[ -n "$database" ]]; then docker rm -fv "$database" >/dev/null || true; fi
  if [[ -n "$network" ]]; then docker network rm "$network" >/dev/null || true; fi
}
trap cleanup EXIT

case "$app" in
  express-demo) path=/api/message; expected='Hello from the Express API!' ;;
  fastify-typescript-starter)
    port=8080
    path=/user/7078bc23-9dd6-460d-8b93-082254fee63a
    options=(-H 'Authorization: Bearer xxx')
    expected='John' ;;
  nestjs-starter)
    path=/api/health
    expected='"status":"ok"'
    # The health endpoint runs a real SQL query. Keep the test DB off the host.
    network=$(docker network create "smoke-$$")
    database=$(docker run -d --network "$network" --network-alias db \
      -e POSTGRES_PASSWORD=smoke postgres:16-alpine)
    ;;
  next-starter) path=/en/; expected='<html' ;;
  vite-react-boilerplate|vitereact-docker-template)
    port=80; path=/; expected='id="root"' ;;
  *) echo "No smoke test configured for $app" >&2; exit 1 ;;
esac

args=()
if [[ -n "$network" ]]; then
  args=(--network "$network" -e SECRET=smoke-only
    -e 'DATABASE_URL=postgres://postgres:smoke@db:5432/postgres?sslmode=disable')
fi
container=$(docker run -d -p "127.0.0.1::$port" "${args[@]}" "$image")
address=$(docker port "$container" "$port/tcp")
for attempt in {1..30}; do
  [[ $(docker inspect -f '{{.State.Running}}' "$container") == true ]] || break
  if body=$(curl -fsS --max-time 3 "${options[@]}" "http://$address$path") &&
     [[ "$body" == *"$expected"* ]]; then
    echo "$app passed smoke test: $path"
    exit 0
  fi
  sleep 2
done
echo "$app failed smoke test: $path" >&2
docker logs --tail 80 "$container" >&2
exit 1
