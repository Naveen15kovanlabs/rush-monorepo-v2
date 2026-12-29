const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createRequire } = require('node:module');
const appRequire = createRequire(require.resolve('../../apps/express-demo/package.json'));

test('message handler returns the greeting as JSON', (t) => {
  const { application } = appRequire('express');
  const get = t.mock.method(application, 'get');
  t.mock.method(application, 'listen', () => {});
  appRequire('./server.js');
  const route = get.mock.calls.find(({ arguments: args }) => args[0] === '/api/message');
  const json = t.mock.fn();
  route.arguments[1]({}, { json });
  assert.deepEqual(json.mock.calls[0].arguments[0], { message: 'Hello from the Express API!' });
});
