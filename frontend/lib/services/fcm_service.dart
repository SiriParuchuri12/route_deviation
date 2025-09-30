// fcm_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';

class FcmService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  // Request permission & get token
  static Future<String?> initAndGetToken() async {
    NotificationSettings settings = await _messaging.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      print("FCM permission denied");
    }
    String? token = await _messaging.getToken();
    print("FCM Token: $token");
    // handle foreground messages
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print(
        'Foreground message: ${message.notification?.title} - ${message.notification?.body}',
      );
    });
    return token;
  }
}
