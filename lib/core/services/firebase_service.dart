import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Safe Firebase bootstrap for project `apnasbte`.
///
/// Does not fail builds or app launch when `lib/firebase_options.dart` or
/// `android/app/google-services.json` have not yet been generated.
///
/// Once you run `flutterfire configure --project=apnasbte`:
/// 1. Import `../../firebase_options.dart`.
/// 2. Pass `options: DefaultFirebaseOptions.currentPlatform` to `Firebase.initializeApp(...)`.
final class FirebaseService {
  const FirebaseService._();

  static const String projectId = 'apnasbte';
  static const String androidPackageName = 'in.apnasbte.apna_sbte';
  static const String noticesTopic = 'sbte_notices';

  static bool _isFirebaseReady = false;
  static String _statusMessage = 'Firebase not initialized yet.';

  /// `true` once Firebase Core has initialized cleanly for `apnasbte`.
  static bool get isFirebaseReady => _isFirebaseReady;

  /// Human-readable initialization status for logs/diagnostics.
  static String get statusMessage => _statusMessage;

  /// Short user-facing status label for Settings diagnostics.
  static String get shortStatus => _isFirebaseReady
      ? 'Connected to $projectId (FCM active)'
      : 'Pending google-services.json ($androidPackageName) — Live Official Feed active';

  /// Attempts to initialize Firebase Core and subscribe to the `sbte_notices` FCM topic.
  ///
  /// Any configuration error is caught cleanly so live official feed & offline features keep working.
  static Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _isFirebaseReady = true;
      _statusMessage = 'Firebase connected ($projectId).';
      debugPrint('[FirebaseService] $_statusMessage');
      await _configureMessaging();
    } catch (error) {
      _isFirebaseReady = false;
      _statusMessage =
          'Firebase not configured yet for "$projectId" (register Android package '
          '"$androidPackageName" and add google-services.json). ($error)';
      debugPrint('[FirebaseService] $_statusMessage');
    }
  }

  static Future<void> _configureMessaging() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (!kIsWeb) {
        await messaging.subscribeToTopic(noticesTopic);
        debugPrint('[FirebaseService] Subscribed to FCM topic "$noticesTopic".');
      }
    } catch (error) {
      debugPrint('[FirebaseService] FCM setup skipped: $error');
    }
  }
}
