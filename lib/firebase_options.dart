// Этот файл в GitHub Actions перезаписывает команда
//   flutterfire configure --project=... --out=lib/firebase_options.dart --yes
// (неинтерактивно, через сервисный аккаунт). Если её шаг не сработал,
// используется этот запасной вариант: параметры берутся из --dart-define.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => const FirebaseOptions(
        apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
        authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
        projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
        appId: String.fromEnvironment('FIREBASE_APP_ID'),
        messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
        databaseURL: String.fromEnvironment('FIREBASE_DATABASE_URL'),
        storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      );
}
