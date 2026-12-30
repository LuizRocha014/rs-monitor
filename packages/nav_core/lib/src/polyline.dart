import 'geo.dart';

/// Decodifica uma polyline codificada (algoritmo do Google). O Valhalla usa precisão 6 (1e-6 grau).
List<GeoPoint> decodePolyline(String encoded, {int precision = 6}) {
  final factor = _pow10(precision);
  final points = <GeoPoint>[];
  var index = 0, lat = 0, lon = 0;

  int next() {
    var result = 0, shift = 0, b = 0;
    do {
      if (index >= encoded.length) throw const FormatException('Polyline truncada');
      b = encoded.codeUnitAt(index++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    lat += next();
    lon += next();
    points.add(GeoPoint(latitude: lat / factor, longitude: lon / factor));
  }
  return points;
}

/// Codifica (usado nos testes e para guardar rotas compactas).
String encodePolyline(List<GeoPoint> points, {int precision = 6}) {
  final factor = _pow10(precision);
  final out = StringBuffer();
  var prevLat = 0, prevLon = 0;

  void write(int value) {
    var v = value < 0 ? ~(value << 1) : value << 1;
    while (v >= 0x20) {
      out.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    out.writeCharCode(v + 63);
  }

  for (final p in points) {
    final lat = (p.latitude * factor).round();
    final lon = (p.longitude * factor).round();
    write(lat - prevLat);
    write(lon - prevLon);
    prevLat = lat;
    prevLon = lon;
  }
  return out.toString();
}

double _pow10(int n) {
  var f = 1.0;
  for (var i = 0; i < n; i++) {
    f *= 10;
  }
  return f;
}
