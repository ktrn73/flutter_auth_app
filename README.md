# flutter_auth_app

Flutter-приложение с авторизацией через **Supabase** и **Firebase**
(GitHub, Google/Gmail, Apple, email + пароль).

После входа показывается имя пользователя, список из БД (с сортировкой по столбцу,
обновляется в реальном времени), удаление записей для роли `admin` и кнопка «Выйти».

## GitHub Actions → GitHub Pages

Workflow `.github/workflows/deploy.yml` при каждом push в `main`:
1. ставит Flutter (ubuntu + subosito/flutter-action);
2. выполняет `flutter create .` и `flutter build web`;
3. публикует `build/web` на GitHub Pages.

Settings → Pages → Source: **GitHub Actions**.

## Ключи (Settings → Secrets and variables → Actions)

| Secret | Где взять |
|---|---|
| `SUPABASE_URL`, `SUPABASE_ANON_KEY` | Supabase → Project Settings → API |
| `FIREBASE_API_KEY`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_PROJECT_ID`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_DATABASE_URL` | Firebase → Project settings → Your apps (Web) |
| `ADMIN_EMAILS` | email-ы администраторов через запятую (роль admin) |

## Базы данных

**Supabase**: таблица `Users` (`id`, `username`, `password`, `created_at`), RLS отключён,
для realtime таблица добавлена в публикацию `supabase_realtime`
(Database → Replication или `alter publication supabase_realtime add table "Users";`).

**Firebase**: Realtime Database, узел `users`. Realtime — через `onValue`.

## Провайдеры входа
- Supabase → Authentication → Sign In / Providers: включить GitHub, Google, Apple;
  в URL Configuration добавить адрес GitHub Pages в Redirect URLs.
- Firebase → Authentication → Sign-in method: Email, Google, GitHub, Apple;
  в Settings → Authorized domains добавить `<логин>.github.io`.
- Для Apple нужен платный Apple Developer account. Yandex и VK в Supabase/Firebase
  «из коробки» нет — нужен свой OAuth-сервер.
