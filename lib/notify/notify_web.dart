import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Да, уведомление в браузер прислать можно: Notification API.
/// Браузер сначала спрашивает разрешение (значок слева в адресной строке).
Future<String> showBrowserNotification(String title, String body) async {
  final permission = (await web.Notification.requestPermission().toDart).toDart;
  if (permission != 'granted') {
    return 'Разрешение на уведомления: $permission';
  }
  web.Notification(title, web.NotificationOptions(body: body));
  return 'Уведомление показано';
}
