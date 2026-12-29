const { test } = require('node:test');
const assert = require('node:assert/strict');
const configuration = require('../../apps/nestjs-starter/dist/src/config/configuration').default;

test('configuration converts port and database pool settings to numbers', () => {
  Object.assign(process.env, {
    SECRET: 'test-only', PORT: '4321', POOL_SIZE: '4',
    DATABASE_URL: 'postgres://localhost/test',
  });
  const config = configuration();
  assert.equal(config.port, 4321);
  assert.deepEqual(config.database, { url: process.env.DATABASE_URL, poolSize: 4 });
});
