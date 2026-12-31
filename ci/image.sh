#!/usr/bin/env bash
set -euo pipefail
app=$1
sha=$(git -C "apps/$app" rev-parse HEAD)
dir=$(jq -er --arg app "$app" '.projects[] | select((.projectFolder | split("/")[1]) == $app) | .projectFolder' rush.json)
ctx=$(mktemp -d)
mkdir "$ctx/app"
case "$app" in
  vite-react-boilerplate|vitereact-docker-template)
    test -f "$dir/dist/index.html"
    cp -a "$dir/dist/." "$ctx/app/"
    cp ci/nginx.conf "$ctx/"
    recipe=static ;;
  next-starter)
    cp -a "$dir/.next/standalone/." "$ctx/app/"
    # Next's standalone trace can include Storybook's build-only esbuild binaries.
    cp ci/next.dockerignore "$ctx/.dockerignore"
    target="$ctx/app/apps/next-starter"
    test -f "$target/server.js"
    cp -a "$dir/public" "$target/"
    cp -a "$dir/.next/static" "$target/.next/"
    recipe=next ;;
  *)
    package=$(jq -r .name "$dir/package.json")
    pnpm --dir common/temp --filter "$package" --fail-if-no-match deploy --prod "$ctx/deploy"
    mv "$ctx/deploy/node_modules" "$ctx/app/"
    cp "$dir/package.json" "$ctx/app/"
    case "$app" in
      express-demo) cp -a "$dir/server.js" "$dir/public" "$ctx/app/"; entry=server.js ;;
      nestjs-starter)
        cp -a "$dir/dist" "$ctx/app/"
        # Nest generates src/schema.gql at startup as the non-root node user.
        mkdir "$ctx/app/src"
        entry=dist/src/main.js ;;
      fastify-typescript-starter) cp -a "$dir/dist" "$ctx/app/"; entry=dist/server.js ;;
      *) exit 1 ;;
    esac
    test -f "$ctx/app/$entry"
    recipe=node ;;
esac
build=(docker build)
if [[ ${IMAGE_CACHE_GHA:-} == 1 ]]; then
  build=(docker buildx build --load
    --cache-from "type=gha,version=2,scope=image-$app"
    --cache-to "type=gha,version=2,scope=image-$app,mode=max,ignore-error=true")
fi
"${build[@]}" -f "ci/$recipe.Dockerfile" --build-arg "ENTRY=${entry:-}" \
  --label "org.opencontainers.image.revision=$sha" \
  --label "org.opencontainers.image.source=https://github.com/$GITHUB_REPOSITORY" \
  -t "local/$app:$sha" "$ctx"
docker save -o "images/$app.$sha.tar" "local/$app:$sha"
