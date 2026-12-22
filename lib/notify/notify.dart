// Локальное уведомление в браузер (Notification API).
// В web-сборке используется notify_web.dart, в Android — заглушка.
export 'notify_stub.dart' if (dart.library.js_interop) 'notify_web.dart';
