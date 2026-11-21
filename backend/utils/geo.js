// Jarak antara dua koordinat (meter) dengan rumus Haversine.
const R_EARTH_M = 6371000;
const rad = (d) => (d * Math.PI) / 180;

function haversineM(lat1, lng1, lat2, lng2) {
  const dLat = rad(lat2 - lat1);
  const dLng = rad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLng / 2) ** 2;
  return 2 * R_EARTH_M * Math.asin(Math.min(1, Math.sqrt(a)));
}

module.exports = { haversineM };
