import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'route_checker.dart';

class RouteDeviationMonitor {
  final RouteDeviationChecker checker;
  final Duration durationThreshold;
  StreamSubscription<Position>? _positionStream;
  DateTime? _deviationStart;

  RouteDeviationMonitor({
    required this.checker,
    this.durationThreshold = const Duration(minutes: 2),
  });

  void start(void Function() onDeviation) {
    _positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen((pos) {
          LatLng current = LatLng(pos.latitude, pos.longitude);

          if (checker.isOffRoute(current)) {
            _deviationStart ??= DateTime.now();
            if (DateTime.now().difference(_deviationStart!) >
                durationThreshold) {
              onDeviation();
              _deviationStart = null;
            }
          } else {
            _deviationStart = null;
          }
        });
  }

  void stop() {
    _positionStream?.cancel();
  }
}
