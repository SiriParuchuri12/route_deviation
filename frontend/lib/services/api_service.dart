// lib/services/api_service.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class ApiService {
  // Use your actual LAN IP, ensuring your Node.js server is running on it.
  static const String baseUrl = "http://192.168.1.13:5000";

  // --- MISSING METHODS ADDED ---

  // 1. Method to start the ride and save the planned route/token
  static Future<String> startRide(
    String rideId,
    List<Map<String, double>> plannedRoute, // Expects the List<Map> format
    String fcmToken,
  ) async {
    final url = Uri.parse("$baseUrl/ride/start");

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "rideId": rideId,
        "plannedRoute": plannedRoute, // Sends the list of maps
        "fcmToken": fcmToken,
      }),
    );
    // Return the server response body (status message)
    return response.body;
  }

  // 2. Method for manual deviation testing
  static Future<String> manualDeviation(String rideId) async {
    final url = Uri.parse(
      "$baseUrl/ride/deviation",
    ); // Assuming a test endpoint

    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"rideId": rideId}),
    );
    return response.body;
  }

  // --- EXISTING METHODS (UNCHANGED) ---

  static Future<void> sendDeviationAlert(String rideId, LatLng location) async {
    final url = Uri.parse("$baseUrl/deviation");
    await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "rideId": rideId,
        "lat": location.latitude,
        "lng": location.longitude,
      }),
    );
  }

  static Future<void> sendSafetyResponse(String rideId, bool safe) async {
    final url = Uri.parse("$baseUrl/ride/safety-response");
    await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"rideId": rideId, "safe": safe}),
    );
  }
}
