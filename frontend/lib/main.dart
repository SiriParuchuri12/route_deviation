// main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'screens/home_screen.dart';
import 'services/api_service.dart';

// Required for background messages (if you want to process them)
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Handling a background message: ${message.messageId}');
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();

    _initFCM();

    // check if app launched from notification
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleMessageOpen(message);
      }
    });

    // when app is in background and user taps notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpen);

    // when app is in foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.data['type'] == 'safety_check') {
        final rideId = message.data['rideId'];
        _showSafetyDialog(rideId);
      }
    });
  }

  void _handleMessageOpen(RemoteMessage message) {
    if (message.data['type'] == 'safety_check') {
      final rideId = message.data['rideId'];
      _showSafetyDialog(rideId);
    }
  }

  void _showSafetyDialog(String rideId) {
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;

    // prevent multiple dialogs
    if (ModalRoute.of(ctx)?.isCurrent != true) {
      // still attempt to show
    }

    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('⚠️ Safety Check'),
          content: const Text('Are you safe?'),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                // SILENT FIX: Send response to backend without showing SnackBar
                await ApiService.sendSafetyResponse(rideId, true);
                print("Safety Response: YES sent to backend for $rideId");
              },
              child: const Text('Yes'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                // SILENT FIX: Send response to backend without showing SnackBar
                await ApiService.sendSafetyResponse(rideId, false);
                print("Safety Response: NO sent to backend for $rideId");
              },
              child: const Text('No'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _initFCM() async {
    final messaging = FirebaseMessaging.instance;

    // Request notification permissions
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    print('User granted permission: ${settings.authorizationStatus}');

    // print device token (for debugging)
    String? token = await messaging.getToken();
    if (token == null) {
      print("❌ Failed to get FCM Token");
    } else {
      print("✅ FCM Token: $token");
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Route Deviation App',
      navigatorKey: navigatorKey,
      home: const HomeScreen(),
    );
  }
}
