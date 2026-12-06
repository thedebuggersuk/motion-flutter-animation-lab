import 'dart:math' as math;

import 'land_grid.dart';

/// A continuous projection between an equirectangular map (t = 0) and an
/// orthographic globe (t = 1).
///
/// The map is wrapped onto a sphere whose radius is `R / t`, with longitude
/// and latitude angles scaled by `t`. Arc length is preserved, so as `t`
/// approaches zero the sphere's front cap flattens into the plate carrée map
/// and as `t` reaches one the full Earth is wrapped onto a sphere of radius
/// `R`. Every geographic point follows one smooth path the whole way:
/// nothing is cross-faded.
class GlobeProjection {
  const GlobeProjection({required this.t, required this.radius, required this.centerLon, required this.tilt});

  /// 0 = flat map, 1 = globe.
  final double t;

  /// Interpolated sphere radius in logical pixels (see [radiusFor]).
  final double radius;

  /// Longitude at the centre of the view, radians.
  final double centerLon;

  /// Globe tilt (rotation about the screen X axis), radians. Faded in by t.
  final double tilt;

  /// Globe radius that keeps the flat map exactly [flatWidth] wide at t = 0
  /// and [globeRadius] at t = 1.
  static double radiusFor(double t, double flatWidth, double globeRadius) {
    final flatR = flatWidth / (2 * math.pi);
    final e = t * t * (3 - 2 * t);
    return flatR + (globeRadius - flatR) * e;
  }

  /// Projects latitude/longitude (radians) to a screen offset relative to
  /// the view centre and a visibility/lighting term.
  ProjectedPoint project(double lat, double lon) {
    var dl = lon - centerLon;
    // Wrap so the map scrolls seamlessly.
    dl = (dl + math.pi) % (2 * math.pi);
    if (dl < 0) dl += 2 * math.pi;
    dl -= math.pi;

    final k = t.clamp(0.0005, 1.0);
    final rho = radius / k;
    final a = dl * k;
    final b = lat * k;

    final cb = math.cos(b);
    final x = rho * cb * math.sin(a);
    final y = rho * math.sin(b);
    final z = rho * cb * math.cos(a);

    // Tilt only exists once the map has become (mostly) a globe.
    final tl = tilt * t;
    final ct = math.cos(tl);
    final st = math.sin(tl);
    // Rotate about the sphere centre, which sits at depth rho behind the
    // flat map plane.
    final zc = z;
    final y2 = y * ct + zc * st;
    final z2 = -y * st + zc * ct;

    // Unit normal in view space.
    final nx = x / rho;
    final ny = y2 / rho;
    final nz = z2 / rho;

    return ProjectedPoint(x, -y2, nz, nx, -ny);
  }
}

class ProjectedPoint {
  const ProjectedPoint(this.dx, this.dy, this.facing, this.nx, this.ny);

  /// Screen-space offset from the view centre (y grows downward).
  final double dx;
  final double dy;

  /// Z component of the surface normal: 1 facing viewer, <0 hidden.
  final double facing;

  /// Screen-space normal components, for lighting.
  final double nx;
  final double ny;
}

/// Land cells decoded from [kLandGrid], as (lat, lon) radians.
class LandDots {
  LandDots._(this.lat, this.lon);

  final List<double> lat;
  final List<double> lon;

  int get length => lat.length;

  static LandDots? _cache;

  static LandDots get instance => _cache ??= _decode();

  static LandDots _decode() {
    final lat = <double>[];
    final lon = <double>[];
    const deg = math.pi / 180;
    for (var r = 0; r < kLandGrid.length; r++) {
      final row = kLandGrid[r];
      final la = (kLandGridTopLat - r * kLandGridStep) * deg;
      for (var c = 0; c < row.length; c++) {
        if (row.codeUnitAt(c) == 49) {
          lat.add(la);
          lon.add((-180 + kLandGridStep / 2 + c * kLandGridStep) * deg);
        }
      }
    }
    return LandDots._(lat, lon);
  }
}
