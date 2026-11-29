const _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';

/// Codifica latitude e longitude em geohash (padrão de 9 caracteres, ~5 m).
///
/// Guardado em `midiaGeo.geohash` para permitir consultas por proximidade
/// no Firestore sem índices geoespaciais.
String encodeGeohash(double latitude, double longitude, {int precision = 9}) {
  var latMin = -90.0, latMax = 90.0;
  var lngMin = -180.0, lngMax = 180.0;
  final buffer = StringBuffer();
  var isLongitude = true;
  var bit = 0;
  var charIndex = 0;

  while (buffer.length < precision) {
    if (isLongitude) {
      final mid = (lngMin + lngMax) / 2;
      if (longitude >= mid) {
        charIndex = (charIndex << 1) | 1;
        lngMin = mid;
      } else {
        charIndex = charIndex << 1;
        lngMax = mid;
      }
    } else {
      final mid = (latMin + latMax) / 2;
      if (latitude >= mid) {
        charIndex = (charIndex << 1) | 1;
        latMin = mid;
      } else {
        charIndex = charIndex << 1;
        latMax = mid;
      }
    }
    isLongitude = !isLongitude;

    if (++bit == 5) {
      buffer.write(_base32[charIndex]);
      bit = 0;
      charIndex = 0;
    }
  }
  return buffer.toString();
}
