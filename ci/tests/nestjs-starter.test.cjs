const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createRequire } = require('node:module');
const appRequire = createRequire(require.resolve('../../apps/nestjs-starter/package.json'));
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

test('compiled NestJS resolvers generate a valid GraphQL schema', async (t) => {
  const { NestFactory } = appRequire('@nestjs/core');
  const { GraphQLSchemaBuilderModule, GraphQLSchemaFactory } = appRequire('@nestjs/graphql');
  const { AuthResolver } = appRequire('./dist/src/modules/auth/resolvers/auth.resolver');
  const { UserResolver } = appRequire('./dist/src/modules/user/resolvers/user.resolver');
  const app = await NestFactory.createApplicationContext(GraphQLSchemaBuilderModule, { logger: false });
  t.after(() => app.close());
  const schema = await app.get(GraphQLSchemaFactory).create([AuthResolver, UserResolver]);
  assert.ok(schema.getMutationType().getFields().loginWithPassword);
  assert.ok(schema.getMutationType().getFields().registerUser);
  assert.ok(schema.getType('Tokens').getFields().accessToken);
});
