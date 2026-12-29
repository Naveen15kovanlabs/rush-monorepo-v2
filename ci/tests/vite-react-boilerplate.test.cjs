const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createRequire } = require('node:module');
const appRequire = createRequire(require.resolve('../../apps/vite-react-boilerplate/package.json'));

test('home greeting changes when switching from English to Spanish', async () => {
  const i18n = appRequire('i18next').createInstance();
  await i18n.init({
    lng: 'en',
    resources: {
      en: { translation: appRequire('./src/assets/locales/en/translations.json') },
      es: { translation: appRequire('./src/assets/locales/es/translations.json') },
    },
  });
  assert.equal(i18n.t('home.greeting'), 'Hello, world!');
  await i18n.changeLanguage('es');
  assert.equal(i18n.t('home.greeting'), '¡Hola, Mundo!');
});
