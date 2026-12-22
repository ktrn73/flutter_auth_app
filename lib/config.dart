// Все настройки приходят при сборке через --dart-define
// (в GitHub Actions — из Secrets репозитория). В коде ключей нет.

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

// DSN проекта GlitchTip (формат как у Sentry): https://<key>@app.glitchtip.com/<id>
const glitchtipDsn = String.fromEnvironment('GLITCHTIP_DSN');

// Публичный VAPID-ключ: Firebase → Project settings → Cloud Messaging → Web Push certificates
const fcmVapidKey = String.fromEnvironment('FCM_VAPID_KEY');

// Роли: email-ы администраторов через запятую. Только админ может удалять записи.
const adminEmails = String.fromEnvironment('ADMIN_EMAILS');

// Выставляется в main() после Firebase.initializeApp
bool firebaseReady = false;

bool get supabaseReady => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

bool isAdmin(String? email) {
  if (email == null) return false;
  return adminEmails
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .contains(email.toLowerCase());
}
