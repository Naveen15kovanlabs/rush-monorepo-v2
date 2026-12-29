#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  fastify-typescript-starter) cd "apps/$1"; node_modules/.bin/jest --runInBand ;;
  next-starter) cd "apps/$1"; node_modules/.bin/vitest run ;;
  express-demo|nestjs-starter|vite-react-boilerplate|vitereact-docker-template)
    node --test "ci/tests/$1.test.cjs" ;;
  *) echo "No unit tests configured for $1" >&2; exit 1 ;;
esac
