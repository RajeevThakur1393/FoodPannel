const test = require('node:test');
const assert = require('node:assert/strict');
const { normalizeDeliverySettings, distanceKm, deliveryError } = require('./delivery');

test('canteen range requires a complete, valid location and a positive radius', () => {
  assert.deepEqual(normalizeDeliverySettings({}), { latitude: null, longitude: null, deliveryRadiusKm: null });
  assert.deepEqual(normalizeDeliverySettings({ latitude: '0', longitude: '0', deliveryRadiusKm: '5' }), { latitude: 0, longitude: 0, deliveryRadiusKm: 5 });
  for (const settings of [
    { latitude: 0, longitude: 0 },
    { latitude: 91, longitude: 0, deliveryRadiusKm: 5 },
    { latitude: 0, longitude: -181, deliveryRadiusKm: 5 },
    { latitude: 0, longitude: 0, deliveryRadiusKm: 0 },
    { latitude: null, longitude: 0, deliveryRadiusKm: 5 },
    { latitude: true, longitude: 0, deliveryRadiusKm: 5 },
  ]) assert.equal(normalizeDeliverySettings(settings), null);
});

test('configured canteens reject absent, invalid and out-of-range customer locations', () => {
  const restaurant = { name: 'Canteen', latitude: 0, longitude: 0, deliveryRadiusKm: 5 };
  assert.equal(deliveryError(restaurant, {}).status, 400);
  assert.equal(deliveryError(restaurant, { latitude: 0, longitude: null }).status, 400);
  assert.equal(deliveryError(restaurant, { latitude: 0, longitude: 181 }).status, 400);
  assert.equal(deliveryError(restaurant, { latitude: 0, longitude: 0.1 }).status, 422);
  assert.equal(deliveryError(restaurant, { latitude: 0, longitude: 0.01 }), null);
  assert.equal(deliveryError({ ...restaurant, deliveryRadiusKm: null }, { latitude: 0, longitude: 0 }).status, 409);
});

test('legacy canteens allow delivery without coordinates and validate supplied coordinates', () => {
  assert.equal(deliveryError({}, {}), null);
  assert.equal(deliveryError({}, { latitude: 1 }).status, 400);
  assert.equal(deliveryError({}, { latitude: 0, longitude: 0 }), null);
});

test('great-circle distance uses kilometres and accepts the configured boundary', () => {
  const origin = { latitude: 0, longitude: 0 };
  const destination = { latitude: 0, longitude: 1 };
  const distance = distanceKm(origin, destination);
  assert.ok(Math.abs(distance - 111.195) < 0.01);
  assert.equal(deliveryError({ ...origin, deliveryRadiusKm: distance }, destination), null);
  assert.equal(deliveryError({ ...origin, deliveryRadiusKm: distance - 0.01 }, destination).status, 422);
});
