// Service worker для push-уведомлений Firebase Cloud Messaging.
// Регистрируется через navigator.serviceWorker.register('firebase-messaging-sw.js')
// (это делает и Flutter-плагин firebase_messaging, и страница push.html).
// Значения __FIREBASE_...__ подставляет GitHub Actions при сборке из Secrets.

importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-messaging-compat.js');

const firebaseConfig = {
  apiKey: '__FIREBASE_API_KEY__',
  authDomain: '__FIREBASE_AUTH_DOMAIN__',
  databaseURL: '__FIREBASE_DATABASE_URL__',
  projectId: '__FIREBASE_PROJECT_ID__',
  messagingSenderId: '__FIREBASE_MESSAGING_SENDER_ID__',
  appId: '__FIREBASE_APP_ID__',
};

firebase.initializeApp(firebaseConfig);
const messaging = firebase.messaging();

// Сообщения, которые приходят, когда вкладка закрыта или свёрнута
messaging.onBackgroundMessage((payload) => {
  log('push', payload.notification ? payload.notification.title : 'data');
  // Если в сообщении есть notification, браузер покажет его сам.
  if (!payload.notification) {
    const d = payload.data || {};
    self.registration.showNotification(d.title || 'Новое сообщение', {
      body: d.body || '',
      icon: 'icons/Icon-192.png',
    });
  }
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(clients.openWindow(self.registration.scope));
});

// Проверка, что worker живёт в фоне: раз в 15 секунд пишем в Realtime DB
// последнюю временную метку (узел sw_heartbeat открыт на запись в правилах).
let ticks = 0;
function log(kind, info) {
  ticks++;
  const body = JSON.stringify({
    ts: new Date().toISOString(),
    ticks: ticks,
    kind: kind,
    info: info || '',
  });
  return fetch(firebaseConfig.databaseURL + '/sw_heartbeat/last.json', {
    method: 'PUT',
    body: body,
  }).catch(() => {});
}

setInterval(() => log('interval'), 15000);
self.addEventListener('activate', () => log('activate'));
