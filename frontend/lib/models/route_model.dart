import 'package:google_maps_flutter/google_maps_flutter.dart';

class RouteModel {
  final List<LatLng> points;
  RouteModel({required this.points});

  List<Map<String, double>> toJson() {
    return points.map((p) => {"lat": p.latitude, "lng": p.longitude}).toList();
  }
}
