import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../widgets/common.dart';
import 'firebase_page.dart';

/// Push-уведомления через Firebase Cloud Messaging.
/// 1) Разрешение → 2) токен устройства (getToken с VAPID-ключом) →
/// 3) токен сохраняется в Realtime DB: fcm_tokens/{uid} →
/// 4) отправка: Firebase Console (Messaging) или скрипты Node.js / Python
///    (workflow «Send push notification» в GitHub Actions).
/// В фоне сообщения показывает service worker web/firebase-messaging-sw.js.
class PushPage extends StatelessWidget {
  const PushPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Push-уведомления (FCM)')),
      body: !firebaseReady
          ? firebaseNotConfigured()
          : StreamBuilder<fb.User?>(
              stream: fb.FirebaseAuth.instance.authStateChanges(),
              builder: (context, snap) {
                final user = snap.data;
                if (user == null) return firebaseLogin(context, 'Войдите, чтобы получать push');
                recordFirebaseLogin(user);
                return _PushBody(user: user);
              },
            ),
    );
  }
}

class _PushBody extends StatefulWidget {
  final fb.User user;
  const _PushBody({required this.user});

  @override
  State<_PushBody> createState() => _PushBodyState();
}

class _PushBodyState extends State<_PushBody> {
  final _messaging = FirebaseMessaging.instance;
  StreamSubscription<RemoteMessage>? _onMessage;
  String? _token;
  String? _fid;
  String _status = 'Нажмите кнопку, чтобы разрешить уведомления';
  final _received = <String>[];

  @override
  void initState() {
    super.initState();
    // Сообщения, пришедшие, пока вкладка открыта (foreground)
    _onMessage = FirebaseMessaging.onMessage.listen((m) {
      final text = '${m.notification?.title ?? ''}: ${m.notification?.body ?? m.data}';
      setState(() => _received.insert(0, text));
      showSnack(context, 'Push: $text');
    });
  }

  @override
  void dispose() {
    _onMessage?.cancel();
    super.dispose();
  }

  Future<void> _enable() async {
    try {
      setState(() => _status = 'Запрашиваю разрешение...');
      final settings = await _messaging.requestPermission(provisional: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        setState(() => _status = 'Уведомления запрещены. Разрешите их в настройках сайта (значок слева в адресной строке).');
        return;
      }

      // Токен устройства для отправки сообщений
      // (getToken помечен deprecated в пользу register(), но для отправки
      // через firebase-admin нужен именно этот токен)
      final token = await _messaging.getToken(
        vapidKey: kIsWeb ? fcmVapidKey : null,
        serviceWorkerScriptPath: kIsWeb ? 'firebase-messaging-sw.js' : null,
      );
      if (token == null) {
        setState(() => _status = 'Токен не получен');
        return;
      }
      await FirebaseDatabase.instance.ref('fcm_tokens/${widget.user.uid}').set({
        'token': token,
        'email': widget.user.email,
        'platform': kIsWeb ? 'flutter-web' : 'flutter-android',
        'updatedAt': DateTime.now().toIso8601String(),
      });
      setState(() {
        _token = token;
        _status = 'Готово: токен сохранён в fcm_tokens/${widget.user.uid}';
      });

      // Firebase Installation ID (FID) — новый способ регистрации, как в коде из задания
      _messaging.onRegistered.listen((String installationId) {
        debugPrint('FID: $installationId');
        if (mounted) setState(() => _fid = installationId);
      }).onError((err) {});
      try {
        await _messaging.register(vapidKey: fcmVapidKey);
      } catch (e) {
        debugPrint('register() error: $e');
      }

    } catch (e) {
      setState(() => _status = 'Ошибка: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pushHtml = '${Uri.base.origin}${Uri.base.path}push.html';
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Вы: ${widget.user.email ?? widget.user.uid}'),
      const SizedBox(height: 12),
      if (fcmVapidKey.isEmpty && kIsWeb)
        const Text('VAPID-ключ не задан (секрет FCM_VAPID_KEY).', style: TextStyle(color: Colors.red)),
      FilledButton.icon(
        icon: const Icon(Icons.notifications_active),
        label: const Text('Разрешить уведомления и получить токен'),
        onPressed: _enable,
      ),
      const SizedBox(height: 8),
      Text(_status),
      if (_fid != null) Text('FID: $_fid'),
      if (_token != null) ...[
        const SizedBox(height: 8),
        const Text('Токен устройства (FCM registration token):'),
        SelectableText(_token!, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Скопировать токен'),
          onPressed: () => Clipboard.setData(ClipboardData(text: _token!)),
        ),
      ],
      const Divider(height: 32),
      const Text(
        'Как отправить уведомление:\n'
        '• Firebase Console → DevOps & Engagement → Messaging → «Send test message», вставить токен;\n'
        '• программно: GitHub → Actions → «Send push notification» (Node.js и Python, firebase-admin).',
      ),
      const SizedBox(height: 8),
      SelectableText('Версия на чистом JavaScript (getToken + service worker): $pushHtml'),
      const Divider(height: 32),
      Text('Полученные сообщения (пока страница открыта):',
          style: Theme.of(context).textTheme.titleMedium),
      if (_received.isEmpty) const Text('— пока нет'),
      for (final m in _received) ListTile(dense: true, leading: const Icon(Icons.mail), title: Text(m)),
    ]);
  }
}
