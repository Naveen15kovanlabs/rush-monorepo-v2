# Building six apps with Rush and GitHub Actions

We wanted developers to keep working in their own repositories without having to update a second repository every time they pushed a change. So we kept each app in its own Git repo and brought all six together here as Git submodules.

This parent repository manages the shared dependencies, build commands and Docker images. For a regular code change, you only need to push to the app’s `main` branch. GitHub Actions takes it from there.

## What happens when you push?

Say you fix a route in `express-demo`. The parent still points to the previous Express commit. If we built from that reference, your fix wouldn’t make it into the image.

That’s why the child workflow sends the **exact commit SHA** along with the repository name, path and branch. It uses a temporary GitHub App token to send a `repository_dispatch` event to the parent.

```text
Push to express-demo on main
    ↓
Child workflow sends the commit SHA
    ↓
Parent verifies the commit and checks it out
    ↓
Rush installs dependencies with PNPM and builds Express
    ↓
Unit tests run, then Docker packages Express
    ↓
The container smoke test and Trivy scan pass
    ↓
The publish job downloads only the Express image and pushes it to GHCR
    ↓
Parent records the new Express commit
```

That last step is the **submodule pin update**. A pin is simply the commit the parent remembers for each app. If the build or image push fails, the pin stays where it was. If two apps finish around the same time, the workflow fetches the latest parent commit and retries without overwriting the other app’s update.

We tested this first with Express, then pushed the other five updates close together. All six images were published, and we verified that the parent recorded the correct commit for every app.

## Which apps get built?

| What changed? | What the parent does |
| --- | --- |
| One child app | Builds and publishes only that app’s image. |
| Only submodule pins in the parent | Builds the apps whose pins changed. |
| Only the parent README or files under `docs/` | Skips image jobs. These paths are also ignored when mixed with pin changes. |
| Shared Rush settings, the lockfile or other parent files | Checks all six because the change could affect more than one app. |
| A pull request in the parent | Runs the relevant builds without publishing images. |

To verify a specific app or all six, open **Actions → Rush images → Run workflow** in the parent. Manual runs use the commits recorded in the parent. Only runs on `main` can publish.

Each image job checks out all project manifests but installs only the selected Rush package and its dependencies. CI uses [Rush output settings](ci/rush-project.json) for the four apps that generate `dist/`. Next.js caches its standalone server, static assets and generated license file directly because the server includes symlinks. Express always runs its syntax check. Cache keys include the child commit, Node version, platform, Rush configuration, lockfile and image workflow. Cache hits do not bypass unit tests, image packaging, smoke tests or scanning.

## What blocks publishing?

Each selected app runs its own [image workflow](.github/workflows/image.yml). A failed build, [unit test](ci/unit.sh), [container smoke test](ci/smoke.sh), or Trivy scan blocks that app without cancelling the others. Shared failures such as an invalid Rush lockfile can still affect every app.

The smoke test starts the image and checks an HTTP response. NestJS also gets a temporary PostgreSQL database for its health endpoint. Trivy scans the exact image archive for critical vulnerabilities, including those without a fix. Pull requests run the checks without publishing. Only successful main-branch builds upload an app-specific archive to a separate publishing job.

## Where to find an image

Open [GitHub Packages](https://github.com/Naveen15kovanlabs?tab=packages&repo_name=rush-monorepo-v2) and select the app. Each new build appears as a version of the same package.

For example, one Express image was tagged `abb12da-b8c6e0b` (shortened here). The first part identifies the Express commit. The second identifies the parent commit used for the build. This lets us tell two builds apart even when only the shared configuration changed.

The workflow uses both full SHAs and skips tags that already exist. It stops after publishing and updating the pin. It doesn’t deploy the app.

## The six applications

We use the standalone `next-starter` project instead of pulling in the entire Next.js repository. The table shows how each child directory maps to its package in [rush.json](rush.json).

| Child path | Fork source | Rush name | Build |
| --- | --- | --- | --- |
| apps/vite-react-boilerplate | [RicardoValdovinos](https://github.com/RicardoValdovinos/vite-react-boilerplate) | vite-react-boilerplate | tsc && vite build |
| apps/vitereact-docker-template | [Buronn](https://github.com/Buronn/ViteReact-Docker-Template) | app (frontend/app) | vite build |
| apps/next-starter | [allaboutapps](https://github.com/allaboutapps/next-starter) | next_starter | pnpm license-check && next build |
| apps/express-demo | [peterthordimitra](https://github.com/peterthordimitra/express-demo) | express-demo | node --check server.js |
| apps/fastify-typescript-starter | [inian](https://github.com/inian/fastify-typescript-starter) | fastify-typescipt-starter | tsc -p tsconfig.json |
| apps/nestjs-starter | [wavezync](https://github.com/wavezync/nestjs-starter) | wavezync-nest-starter | nest build |

## What each folder does

| Folder | Purpose |
| --- | --- |
| [apps/](apps/) | Holds the six child repositories as Git submodules. |
| [.github/workflows/](.github/workflows/) | Contains the [parent workflow](.github/workflows/images.yml) that coordinates builds, publishing and pin updates. |
| [common/](common/) | Holds shared Rush settings, the PNPM lockfile and Rush command launchers. |
| [ci/](ci/) | Contains the shell scripts and Docker recipes used by the parent workflow. |
| [templates/](templates/) | Holds a copy of the [child notification workflow](templates/notify-parent.yml) for reuse. Editing this template does not update existing children. |
| `.tools/` | Optional local tools, test files and logs. Git ignores this folder, and GitHub Actions does not need it. |

### Inside the CI folder

- [select.sh](ci/select.sh) chooses which apps to build.
- [image.sh](ci/image.sh) packages the build output using the [React](ci/static.Dockerfile), [Next.js](ci/next.Dockerfile) or [Node.js](ci/node.Dockerfile) Dockerfile. [nginx.conf](ci/nginx.conf) controls how Nginx serves the React apps.
- [pin.sh](ci/pin.sh) updates the child commit recorded in the parent and retries if another update lands first.

## Working locally

Use Node.js 24. The workspace pins Rush 5.177.1 and PNPM 9.15.9. To get the parent and all six apps together, run:

```sh
git clone --recurse-submodules https://github.com/Naveen15kovanlabs/rush-monorepo-v2.git
cd rush-monorepo-v2
node common/scripts/install-run-rush.js install
node common/scripts/install-run-rush.js rebuild
```

To build just Express after installing dependencies, run:

```sh
node common/scripts/install-run-rush.js rebuild --to express-demo
```

If you change an app’s dependencies, the shared PNPM lockfile may need an update. Check out the new child commit, run `node common/scripts/install-run-rush.js update` from the parent and rebuild. Submit the updated lockfile and child pin together in a parent pull request.

The Next.js build needs PNPM on your PATH for its license check. On Windows, use `pnpm start` inside the app after building. CI creates the standalone package on Linux to avoid Windows symlink permission issues.

## How we connected the repositories

We installed a private GitHub App on **rush-monorepo-v2 only** with **Contents: Read and write** and the default **Metadata: Read** permission. We left webhooks disabled because each child workflow sends the notification itself.

Each trusted child repository has a copy of [notify-parent.yml](templates/notify-parent.yml) in its own `.github/workflows/` directory. Under **Settings → Secrets and variables → Actions**, we configured:

| Name | Type | Value |
| --- | --- | --- |
| `APP_CLIENT_ID` | Variable | The GitHub App’s Client ID, not its numeric App ID. |
| `APP_PRIVATE_KEY` | Secret | The complete private key, including the PEM header and footer. |

Keep the key out of Git and restrict who can change child workflows. Anyone who can use the key can request a token with write access to the parent.

The parent uses its own `GITHUB_TOKEN` to publish packages and update pins. It needs `packages: write` for GHCR and `contents: write` for pin updates. Branch rules must allow those updates on `main`. No personal access token is needed.

This setup assumes public child repositories under the same owner. If you reuse it elsewhere, check the [submodule URLs](.gitmodules), the owner and parent name in each notifier, and the selected branches. The notifier derives each child path from the lowercase repository name.
