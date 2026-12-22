// Учебное Flutter-приложение (курс «Мобильная разработка»).
// Главное меню → отдельные экраны через именованные маршруты (pushNamed).
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'config.dart';
import 'firebase_options.dart';
import 'pages/extras_page.dart';
import 'pages/firebase_page.dart';
import 'pages/firestore_page.dart';
import 'pages/http_page.dart';
import 'pages/push_page.dart';
import 'pages/supabase_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (supabaseReady) {
    await sb.Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }

  try {
    final options = DefaultFirebaseOptions.currentPlatform;
    if (options.apiKey.isNotEmpty) {
      await Firebase.initializeApp(options: options);
      firebaseReady = true;
    }
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  // GlitchTip: оборачиваем запуск приложения в SentryFlutter.init —
  // все необработанные ошибки уходят в GlitchTip.
  if (glitchtipDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = glitchtipDsn;
        options.environment = 'github-pages';
        options.tracesSampleRate = 1.0;
      },
      appRunner: () => runApp(const AuthApp()),
    );
  } else {
    runApp(const AuthApp());
  }
}

class AuthApp extends StatelessWidget {
  const AuthApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Auth App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      // После входа через Supabase OAuth браузер возвращается с ?code=... —
      // сразу открываем экран Supabase.
      initialRoute: Uri.base.queryParameters.containsKey('code') ||
              Uri.base.queryParameters.containsKey('error')
          ? '/supabase'
          : '/',
      routes: {
        '/': (_) => const HomeMenu(),
        '/supabase': (_) => const SupabasePage(),
        '/firebase': (_) => const FirebasePage(),
        '/firestore': (_) => const FirestorePage(),
        '/http': (_) => const HttpPage(),
        '/push': (_) => const PushPage(),
        '/extras': (_) => const ExtrasPage(),
      },
    );
  }
}

class MenuItem {
  final String route;
  final IconData icon;
  final String title;
  final String subtitle;
  const MenuItem(this.route, this.icon, this.title, this.subtitle);
}

const menu = [
  MenuItem('/supabase', Icons.bolt, 'Supabase',
      'Вход GitHub / email, таблица Users, realtime вкл/выкл'),
  MenuItem('/firebase', Icons.local_fire_department, 'Firebase Realtime DB',
      'Вход GitHub / Google / email, onValue, сортировка, роли'),
  MenuItem('/firestore', Icons.cloud, 'Firestore',
      'Пользователи после входа, загрузка текста и картинок'),
  MenuItem('/http', Icons.http, 'HTTP + FutureBuilder + GetX',
      'httpbin.org: картинка, JSON-список, запрос раз в 20 секунд'),
  MenuItem('/push', Icons.notifications_active, 'Push-уведомления (FCM)',
      'Токен устройства, VAPID, приём сообщений'),
  MenuItem('/extras', Icons.extension, 'GetX, shared_preferences, GlitchTip',
      'Obx, локальное уведомление в браузер, тестовая ошибка'),
];

class HomeMenu extends StatelessWidget {
  const HomeMenu({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Главное меню')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final m in menu)
                Card(
                  child: ListTile(
                    leading: Icon(m.icon, size: 32),
                    title: Text(m.title),
                    subtitle: Text(m.subtitle),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pushNamed(context, m.route),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                'Supabase: ${supabaseReady ? 'подключён' : 'нет ключей'}  •  '
                'Firebase: ${firebaseReady ? 'подключён' : 'нет ключей'}  •  '
                'GlitchTip: ${glitchtipDsn.isNotEmpty ? 'подключён' : 'нет DSN'}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
