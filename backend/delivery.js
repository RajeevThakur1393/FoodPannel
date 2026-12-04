const hasValue = value => value !== undefined && value !== null && !(typeof value === 'string' && value.trim() === '');

function numberValue(value) {
  if (!hasValue(value) || (typeof value !== 'number' && typeof value !== 'string')) return null;
  const number = Number(value);
  return Number.isFinite(number) ? number : null;
}

function coordinates(value) {
  const latitude = numberValue(value?.latitude);
  const longitude = numberValue(value?.longitude);
  if (latitude === null || longitude === null || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) return null;
  return { latitude, longitude };
}

function normalizeDeliverySettings(restaurant) {
  const values = [restaurant.latitude, restaurant.longitude, restaurant.deliveryRadiusKm];
  if (values.every(value => !hasValue(value))) return { latitude: null, longitude: null, deliveryRadiusKm: null };
  const location = coordinates(restaurant);
  const radius = numberValue(restaurant.deliveryRadiusKm);
  if (!location || radius === null || radius <= 0) return null;
  return { ...location, deliveryRadiusKm: radius };
}

function distanceKm(a, b) {
  const rad = Math.PI / 180;
  const dLat = (b.latitude - a.latitude) * rad;
  const dLon = (b.longitude - a.longitude) * rad;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) * Math.sin(dLon / 2) ** 2;
  return 6371.0088 * 2 * Math.asin(Math.sqrt(Math.min(1, h)));
}

function deliveryError(restaurant, address) {
  const settings = normalizeDeliverySettings(restaurant);
  if (!settings) return { status: 409, message: `Delivery location is not configured correctly for ${restaurant.name || 'this canteen'}` };
  const hasAddressLocation = hasValue(address?.latitude) || hasValue(address?.longitude);
  const customerLocation = coordinates(address);
  if (settings.deliveryRadiusKm !== null && !customerLocation) return { status: 400, message: `Please provide a valid delivery location for ${restaurant.name || 'this canteen'}` };
  if (hasAddressLocation && !customerLocation) return { status: 400, message: 'Please provide a valid delivery location' };
  if (settings.deliveryRadiusKm !== null && distanceKm(settings, customerLocation) > settings.deliveryRadiusKm) return { status: 422, message: `Delivery address is outside the delivery range for ${restaurant.name || 'this canteen'}` };
  return null;
}

module.exports = { coordinates, normalizeDeliverySettings, distanceKm, deliveryError };
