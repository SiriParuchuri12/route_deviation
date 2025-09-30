import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class RouteDeviationChecker {
  final List<LatLng> route;
  final double deviationThreshold;

  RouteDeviationChecker({required this.route, this.deviationThreshold = 200});

  bool isOffRoute(LatLng currentLocation) {
    for (int i = 0; i < route.length - 1; i++) {
      final start = route[i];
      final end = route[i + 1];
      double distance = _distanceToSegment(currentLocation, start, end);
      if (distance <= deviationThreshold) {
        return false;
      }
    }
    return true;
  }

  double _distanceToSegment(LatLng p, LatLng v, LatLng w) {
    final l2 = Geolocator.distanceBetween(
      v.latitude,
      v.longitude,
      w.latitude,
      w.longitude,
    );

    if (l2 == 0.0) {
      return Geolocator.distanceBetween(
        p.latitude,
        p.longitude,
        v.latitude,
        v.longitude,
      );
    }

    double t =
        ((p.latitude - v.latitude) * (w.latitude - v.latitude) +
            (p.longitude - v.longitude) * (w.longitude - v.longitude)) /
        (l2 * l2);

    t = t.clamp(0.0, 1.0);

    LatLng projection = LatLng(
      v.latitude + t * (w.latitude - v.latitude),
      v.longitude + t * (w.longitude - v.longitude),
    );

    return Geolocator.distanceBetween(
      p.latitude,
      p.longitude,
      projection.latitude,
      projection.longitude,
    );
  }
}
