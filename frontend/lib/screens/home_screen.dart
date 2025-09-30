// lib/screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../services/api_service.dart';
import 'map_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _token;
  final String rideId = "ride123"; // demo id

  // Route data format required for API call
  final List<Map<String, double>> rawPlannedRoute = [
    {"lat": 17.4065, "lng": 78.4772},
    {"lat": 17.4155, "lng": 78.4802},
  ];

  @override
  void initState() {
    super.initState();
    initFcm();
  }

  // Uses the Firebase instance to get the token (initialized in main.dart)
  Future<void> initFcm() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (mounted) {
      setState(() => _token = token);
    }
  }

  Future<void> _startRide() async {
    if (_token == null) {
      // NOTE: Keeping this error check visible is generally good practice
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("FCM token not ready")));
      return;
    }

    // 1. API Call (Wrapped in try/catch to prevent navigation crash on network error)
    try {
      final res = await ApiService.startRide(rideId, rawPlannedRoute, _token!);
      // ACTION: Keep print for console debugging
      print("Start Ride API Response: $res");

      // REMOVED: SnackBar showing success/response text is now gone.
    } catch (e) {
      // Show error but continue to map for development/testing
      // The SnackBar here is useful for developer debugging but is removed for production-like silence.
      print("API Error: $e");

      // REMOVED: SnackBar showing API connection failed error is now gone.
    }

    // 2. Data Conversion for MapScreen (List<Map> -> List<LatLng>)
    final List<LatLng> plannedRouteForMap = rawPlannedRoute
        .map((point) => LatLng(point['lat']!, point['lng']!))
        .toList();

    // 3. Navigate to MapScreen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            MapScreen(rideId: rideId, plannedRoute: plannedRouteForMap),
      ),
    );
  }

  Future<void> _manualDeviation() async {
    try {
      final res = await ApiService.manualDeviation(rideId);
      // ACTION: Keep print for console debugging
      print("Manual Deviation Response: $res");

      // REMOVED: SnackBar showing "Manual Deviation Triggered. Response:..." is now gone.
    } catch (e) {
      // ACTION: Keep print for console debugging
      print("Manual Deviation Error: $e");

      // REMOVED: SnackBar showing "Error triggering deviation:..." is now gone.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Route Deviation")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Device token:"),
            SelectableText(
              _token ?? "Fetching token...",
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _startRide,
              child: const Text("Start Ride (save route + token)"),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _manualDeviation,
              child: const Text("Manual Deviation (test)"),
            ),
          ],
        ),
      ),
    );
  }
}
