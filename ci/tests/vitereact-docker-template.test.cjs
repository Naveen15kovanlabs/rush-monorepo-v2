const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createRequire } = require('node:module');
const path = require('node:path');
const root = path.resolve(__dirname, '../../apps/vitereact-docker-template/frontend/app');
const appRequire = createRequire(path.join(root, 'package.json'));

test('App renders the counter initially at zero', async (t) => {
  const vite = await appRequire('vite').createServer({
    root, configFile: false, esbuild: { jsx: 'automatic' },
    optimizeDeps: { disabled: true },
    server: { middlewareMode: true, hmr: false },
  });
  t.after(() => vite.close());
  const { default: App } = await vite.ssrLoadModule('/src/App.jsx');
  const html = appRequire('react-dom/server').renderToStaticMarkup(appRequire('react').createElement(App));
  assert.match(html, /<button[^>]*>count is 0<\/button>/);
});
