# flutter_auth_app

Учебное Flutter-приложение (курс «Мобильная разработка»).
Сайт: **https://ktrn73.github.io/flutter_auth_app/** — собирается и публикуется GitHub Actions.

## Что умеет

Главное меню → экраны через именованные маршруты (`Navigator.pushNamed`):

| Экран | Что внутри |
|---|---|
| **Supabase** | вход GitHub / Google / Apple / email, таблица `Users`, переключатель **Realtime** (вкл — `.stream()`, выкл — `select()` + кнопка «Обновить»), сортировка, удаление для роли `admin`, пароль хранится как SHA-256 |
| **Firebase Realtime DB** | вход GitHub / Google / Apple / email (`signInWithPopup`), узел `users`, Realtime (`onValue`) / разовый `get()` |
| **Firestore** | при входе создаётся документ `users/{uid}` (первый вход — `createdAt`, дальше растёт `loginCount`), загрузка **текста и картинок** в коллекцию `posts` |
| **HTTP + FutureBuilder + GetX** | `Future<String>` с `Future.delayed` (3 с) и `snapshot`, картинка и JSON-список с httpbin.org, GetX-контроллер шлёт запрос **раз в 20 секунд**, `Image.network` / `Image.asset` |
| **Push (FCM)** | разрешение, токен устройства (`getToken` с VAPID), FID (`register` / `onRegistered`), токен сохраняется в `fcm_tokens/{uid}`, приём сообщений |
| **GetX, shared_preferences, GlitchTip** | `GetxController` во внешнем файле и `.obs` прямо в файле (`Obx`), счётчик посещений в `shared_preferences` (аналог cookies), локальное уведомление в браузер, тестовая ошибка в **GlitchTip** |

Ещё:
- `web/index.html` — заставка (иконка + полоска загрузки) вместо белого экрана;
- `web/push.html` — push на чистом JavaScript (`getToken` + `navigator.serviceWorker.register`);
- `web/firebase-messaging-sw.js` — service worker: показывает push в фоне и раз в 15 с пишет метку времени в БД (`sw_heartbeat`) — так видно, что он работает при свёрнутой вкладке;
- `scripts/send_push.js` и `scripts/send_push.py` — программная отправка push (firebase-admin).

## GitHub Actions

| Workflow | Когда | Что делает |
|---|---|---|
| `deploy.yml` | push в `main` | `flutterfire configure` без интерактива (сервисный аккаунт), `flutter build web`, публикация на **GitHub Pages**; при наличии `TGCLOUD_TOKEN` — копия в **Telegram Serverless** (`npx tgcloud push`) |
| `apk.yml` | вручную / тег `v*` | `flutter build apk --release`, APK в **Artifacts** и **Releases** (для RuStore) |
| `send-push.yml` | вручную | отправка push всем токенам: Node.js и/или Python |
| `db-stats.yml` | cron `0 9 * * *` + вручную | считает записи в Firestore, Realtime DB и Supabase, пишет `stats/db-stats.md` и коммитит, если изменилось |

## Секреты (Settings → Secrets and variables → Actions)

| Secret | Где взять |
|---|---|
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Supabase → Project Settings → API |
| `FIREBASE_API_KEY`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_PROJECT_ID`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_DATABASE_URL` | Firebase → Project settings → Your apps (Web) |
| `FCM_VAPID_KEY` | Firebase → Project settings → Cloud Messaging → Web Push certificates |
| `FIREBASE_SERVICE_ACCOUNT` | Firebase → Project settings → Service accounts → Generate new private key (весь JSON) |
| `GLITCHTIP_DSN` | app.glitchtip.com → проект → Settings → Client Keys (DSN) |
| `ADMIN_EMAILS` | email-ы администраторов через запятую |
| `TGCLOUD_TOKEN` | @BotFather → бот → Serverless → CLI Access → Access token (необязательно) |

## Базы данных

- **Supabase**: таблица `Users` (`id`, `username`, `password`, `created_at`), RLS выключен, таблица в публикации `supabase_realtime`.
- **Firebase Realtime DB**: `users`, `fcm_tokens` (доступ — вошедшим), `sw_heartbeat` (открыт для service worker).
- **Firestore**: `users` (заполняется при входе), `posts` (текст + картинка base64).

## Роли

Роль `admin` у email из секрета `ADMIN_EMAILS` — у него появляется кнопка удаления.
Остальные — `user`. В Firebase так же можно хранить роль в `users/{uid}.role` и проверять её в правилах.
