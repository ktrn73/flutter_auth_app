// Программная отправка push-уведомления на Node.js (firebase-admin).
// Берёт все токены из Realtime DB (fcm_tokens/*) и шлёт им сообщение.
//
// Переменные окружения:
//   FIREBASE_SERVICE_ACCOUNT — JSON сервисного аккаунта (Firebase → Project settings → Service accounts)
//   FIREBASE_DATABASE_URL    — адрес Realtime DB
//   PUSH_TITLE, PUSH_BODY, PUSH_LINK — текст уведомления и ссылка (необязательно)
//
// Запуск: npm install firebase-admin && node scripts/send_push.js
const admin = require('firebase-admin');

const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: process.env.FIREBASE_DATABASE_URL,
});

async function main() {
  const snap = await admin.database().ref('fcm_tokens').get();
  const tokens = Object.values(snap.val() || {}).map((t) => t.token).filter(Boolean);
  console.log(`Найдено токенов: ${tokens.length}`);
  if (tokens.length === 0) return;

  const title = process.env.PUSH_TITLE || 'Привет из Node.js';
  const body = process.env.PUSH_BODY || `Отправлено ${new Date().toLocaleString('ru-RU')}`;
  const link = process.env.PUSH_LINK || 'https://ktrn73.github.io/flutter_auth_app/';

  const res = await admin.messaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    webpush: { fcmOptions: { link }, notification: { icon: link + 'icons/Icon-192.png' } },
  });
  console.log(`Успешно: ${res.successCount}, ошибок: ${res.failureCount}`);
  res.responses.forEach((r, i) => {
    if (!r.success) console.log(`  токен #${i}: ${r.error.code} ${r.error.message}`);
  });
  process.exit(0);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
