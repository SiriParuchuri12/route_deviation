import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../services/api_service.dart';

class MapScreen extends StatefulWidget {
  final String rideId;
  final List<LatLng> plannedRoute;

  const MapScreen({
    super.key,
    required this.rideId,
    required this.plannedRoute,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? _mapController;
  StreamSubscription<Position>? _positionStream;
  Marker? _currentMarker;
  bool deviationSent = false;

  @override
  void initState() {
    super.initState();
    _startTracking();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    super.dispose();
  }

  void _startTracking() async {
    LocationPermission permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever)
      return;

    _positionStream =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 10,
          ),
        ).listen((Position pos) {
          LatLng current = LatLng(pos.latitude, pos.longitude);

          setState(() {
            _currentMarker = Marker(
              markerId: const MarkerId("current"),
              position: current,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueGreen,
              ),
            );
          });

          _mapController?.animateCamera(CameraUpdate.newLatLng(current));

          // deviation check
          if (!_isOnRoute(current) && !deviationSent) {
            deviationSent = true;
            ApiService.sendDeviationAlert(widget.rideId, current);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text("⚠️ Route deviation")));
          }
        });
  }

  bool _isOnRoute(LatLng current) {
    const double allowedDistance = 100; // meters
    for (var point in widget.plannedRoute) {
      double distance = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        point.latitude,
        point.longitude,
      );
      if (distance <= allowedDistance) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Ride: ${widget.rideId}")),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: widget.plannedRoute.first,
          zoom: 14,
        ),
        onMapCreated: (controller) => _mapController = controller,
        polylines: {
          Polyline(
            polylineId: const PolylineId("route"),
            points: widget.plannedRoute,
            color: Colors.blue,
            width: 5,
          ),
        },
        markers: {
          Marker(
            markerId: const MarkerId("start"),
            position: widget.plannedRoute.first,
          ),
          Marker(
            markerId: const MarkerId("end"),
            position: widget.plannedRoute.last,
          ),
          if (_currentMarker != null) _currentMarker!,
        },
        myLocationEnabled: true,
      ),
    );
  }
}
