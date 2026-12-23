# Rush image workspace

Node 24, Rush 5.177.1, PNPM 9.15.9. Six independent Git submodules, all on **main**. The parent owns the Rush lock and image recipes. Only the stock Rush-generated launchers are JavaScript; orchestration is Actions and Bash.

| Child path (also RUSH_CHILD_PATH) | Fork source | Rush name | Build |
|---|---|---|---|
| apps/vite-react-boilerplate | [RicardoValdovinos](https://github.com/RicardoValdovinos/vite-react-boilerplate) | vite-react-boilerplate | tsc && vite build |
| apps/vitereact-docker-template | [Buronn](https://github.com/Buronn/ViteReact-Docker-Template) | app (frontend/app) | vite build |
| apps/next-starter | [allaboutapps](https://github.com/allaboutapps/next-starter) | next_starter | pnpm license-check && next build |
| apps/express-demo | [peterthordimitra](https://github.com/peterthordimitra/express-demo) | express-demo | node --check server.js |
| apps/fastify-typescript-starter | [inian](https://github.com/inian/fastify-typescript-starter) | fastify-typescipt-starter | tsc -p tsconfig.json |
| apps/nestjs-starter | [wavezync](https://github.com/wavezync/nestjs-starter) | wavezync-nest-starter | nest build |

## First publication (owner action)

1. Use an empty parent and six public forks under one owner, retaining the original repository names and case. The Next.js app uses the standalone next-starter fork, not the Next.js framework repository. Relative [submodule URLs](.gitmodules) resolve beside the parent; change them to explicit HTTPS .git URLs if names/owners differ. Public read access is assumed; the parent token does not read other private repositories.
2. **Publish all six local child main branches first.** The parent pins local commits, not upstream tips. They include [the notifier](templates/notify-parent.yml), Rush ignores, Express's missing build script, corrected Vite imports, compatible Fastify dependencies and Nest direct dependencies/health typing. From each child directory check `git remote -v`. The next-starter origin already points to the fork. Where origin is missing, add your own remote (`git remote add origin https://github.com/OWNER/REPO.git`) then `git push -u origin main`. Use credentials permitted to add workflow files. Upstream push URLs are disabled locally. If the fork advanced, fetch and merge without force, then update the parent gitlink and lock if needed.
3. Publish parent main last and make it the default branch. Run `git submodule sync --recursive` after setting the parent origin. Enable Actions on each repo. Allow parent **GITHUB_TOKEN** contents:write for fast-forward pin commits to main, and packages:write for GHCR (grant Actions write access on existing packages). Branch rules must allow the bot's pin writes; otherwise reconcile via a reviewed parent PR. Pin pushes via GITHUB_TOKEN do not trigger another push workflow.
4. In each trusted child, set Actions secret **PARENT_DISPATCH_TOKEN** to a fine-grained PAT scoped solely to the parent with **Contents: read/write** (Metadata read implicit), variable **RUSH_CHILD_PATH** from the table, then variable **RUSH_PARENT** = `OWNER/PARENT`. Protect child main and workflow edits: dispatch requires parent write access. No separate registry secret. For a GitHub App instead, install on the parent only with Contents read/write, mint an installation token with `actions/create-github-app-token` in each child using **APP_ID** and **APP_PRIVATE_KEY** and explicit parent owner/repositories, and use its output as GH_TOKEN instead of the PAT. Never commit credentials.
5. Run **Rush images → Run workflow → all** on main, then test a child push and compare its SHA, image and parent gitlink. To change a child branch update both its notification trigger and .gitmodules branch. Keep the parent on main.

## Local checks and CI behavior

After publication clone with `--recurse-submodules`. From the root:

```sh
node common/scripts/install-run-rush.js install
node common/scripts/install-run-rush.js rebuild
# Example: append --to app to rebuild only Buronn's project.
```

The [workflow](.github/workflows/images.yml) checks the child path, repo, branch and full SHA, verifies reachability, then checks out that exact revision. Parent pushes and PRs compare gitlinks; any other change (including shared config/locks) or unavailable base rebuilds all. Manual runs use pinned commits. These apps have no workspace dependents; expand selection before adding shared dependencies. The Next.js build runs a license check before compilation and needs PNPM on PATH. On Windows use the normal production build and `pnpm start` inside the app; standalone packaging requires symlink privileges and is enabled on Linux instead. For the Linux CI standalone output layout, set APP_TRACING_ROOT to the absolute monorepo root before building. Set RUNTIME_ENVIRONMENT to localhost, dev, staging or prod at runtime and configure the template API URLs before using its API features. The images use compiled static files, Next standalone output or PNPM production dependencies; runtime configuration such as Nest database settings is not bundled.

PRs and non-main manual runs never publish. The write-enabled jobs are separate from compilation. GHCR tags are `ghcr.io/<lowercase-owner>/<app-directory>:<child-sha>-<parent-input-sha>` so shared changes get new tags. Existing tags are skipped; restrict other package writers since GHCR tags are mutable outside this workflow. After successful dispatch publication, pinning retries normal non-force pushes against fresh main, preserving unrelated pins and skipping older/equal revisions. Diverged history or concurrent config edits require review and redispatch.

If dependencies change, do not bypass a failed install. Check out the new child commit locally, run `node common/scripts/install-run-rush.js update` and rebuild, then submit the gitlink and updated [Rush configuration](common/config/rush/) together in a parent PR. The parent lock, not individual template lockfiles, controls Rush installs.
