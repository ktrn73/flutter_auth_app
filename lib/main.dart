// Flutter-приложение с авторизацией через Supabase и Firebase.
// Ключи передаются при сборке через --dart-define (в GitHub Actions — из Secrets).
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

// ---------- Настройки (заполняются при сборке) ----------
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

const fbApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const fbAuthDomain = String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
const fbProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
const fbAppId = String.fromEnvironment('FIREBASE_APP_ID');
const fbSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
const fbDatabaseUrl = String.fromEnvironment('FIREBASE_DATABASE_URL');

// Роли: email-ы администраторов через запятую. Только админ может удалять записи.
const adminEmails = String.fromEnvironment('ADMIN_EMAILS');

bool get supabaseReady => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
bool firebaseReady = false;

bool isAdmin(String? email) {
  if (email == null) return false;
  return adminEmails
      .split(',')
      .map((e) => e.trim().toLowerCase())
      .where((e) => e.isNotEmpty)
      .contains(email.toLowerCase());
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseReady) {
    await sb.Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }
  if (fbApiKey.isNotEmpty && fbAppId.isNotEmpty) {
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: fbApiKey,
          authDomain: fbAuthDomain,
          projectId: fbProjectId,
          appId: fbAppId,
          messagingSenderId: fbSenderId,
          databaseURL: fbDatabaseUrl,
        ),
      );
      firebaseReady = true;
    } catch (e) {
      debugPrint('Firebase init error: $e');
    }
  }
  runApp(const AuthApp());
}

class AuthApp extends StatelessWidget {
  const AuthApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Auth App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const HomePage(),
    );
  }
}

/// Главный экран: две вкладки — Supabase и Firebase.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Авторизация: Supabase и Firebase'),
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.bolt), text: 'Supabase'),
            Tab(icon: Icon(Icons.local_fire_department), text: 'Firebase'),
          ]),
        ),
        body: const TabBarView(children: [SupabaseTab(), FirebaseTab()]),
      ),
    );
  }
}

// ======================= SUPABASE =======================

class SupabaseTab extends StatefulWidget {
  const SupabaseTab({super.key});

  @override
  State<SupabaseTab> createState() => _SupabaseTabState();
}

class _SupabaseTabState extends State<SupabaseTab> {
  StreamSubscription<sb.AuthState>? _sub;

  sb.SupabaseClient get _client => sb.Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    if (supabaseReady) {
      _sub = _client.auth.onAuthStateChange.listen((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String get _redirect => '${Uri.base.origin}${Uri.base.path}';

  Future<void> _oauth(sb.OAuthProvider provider) async {
    try {
      await _client.auth.signInWithOAuth(provider, redirectTo: _redirect);
    } catch (e) {
      _snack(context, 'Ошибка входа: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!supabaseReady) {
      return const NotConfigured(
          service: 'Supabase', secrets: 'SUPABASE_URL, SUPABASE_ANON_KEY');
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      return LoginView(
        title: 'Вход через Supabase',
        onEmail: (email, pass, signUp) async {
          if (signUp) {
            await _client.auth.signUp(email: email, password: pass);
          } else {
            await _client.auth.signInWithPassword(email: email, password: pass);
          }
        },
        providers: [
          ProviderButton('GitHub', Icons.code, () => _oauth(sb.OAuthProvider.github)),
          ProviderButton('Google (Gmail)', Icons.mail, () => _oauth(sb.OAuthProvider.google)),
          ProviderButton('Apple', Icons.apple, () => _oauth(sb.OAuthProvider.apple)),
        ],
      );
    }
    final meta = user.userMetadata ?? {};
    final name = (meta['full_name'] ?? meta['name'] ?? meta['user_name'] ?? user.email ?? 'Пользователь').toString();
    return SignedInView(
      name: name,
      email: user.email,
      provider: user.appMetadata['provider']?.toString() ?? '',
      // Realtime: stream() получает изменения таблицы "в прямом эфире"
      // (в Supabase для таблицы нужно включить Realtime / publication).
      rows: _client.from('Users').stream(primaryKey: ['id']).map((list) => list
          .map((r) => DbRow(
                id: r['id'].toString(),
                username: (r['username'] ?? '').toString(),
                extra: (r['created_at'] ?? '').toString(),
              ))
          .toList()),
      onAdd: (text) async {
        await _client.from('Users').insert({'username': text, 'password': '-'});
      },
      onDelete: (id) async {
        await _client.from('Users').delete().eq('id', id);
      },
      onLogout: () async {
        await _client.auth.signOut();
      },
    );
  }
}

// ======================= FIREBASE =======================

class FirebaseTab extends StatelessWidget {
  const FirebaseTab({super.key});

  Future<void> _popup(BuildContext context, fb.AuthProvider provider) async {
    try {
      await fb.FirebaseAuth.instance.signInWithPopup(provider);
    } catch (e) {
      _snack(context, 'Ошибка входа: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!firebaseReady) {
      return const NotConfigured(
          service: 'Firebase',
          secrets: 'FIREBASE_API_KEY, FIREBASE_AUTH_DOMAIN, FIREBASE_PROJECT_ID, '
              'FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID, FIREBASE_DATABASE_URL');
    }
    return StreamBuilder<fb.User?>(
      stream: fb.FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (user == null) {
          return LoginView(
            title: 'Вход через Firebase',
            onEmail: (email, pass, signUp) async {
              final auth = fb.FirebaseAuth.instance;
              if (signUp) {
                await auth.createUserWithEmailAndPassword(email: email, password: pass);
              } else {
                await auth.signInWithEmailAndPassword(email: email, password: pass);
              }
            },
            providers: [
              ProviderButton('GitHub', Icons.code, () => _popup(context, fb.GithubAuthProvider())),
              ProviderButton('Google (Gmail)', Icons.mail, () => _popup(context, fb.GoogleAuthProvider())),
              ProviderButton('Apple', Icons.apple, () => _popup(context, fb.OAuthProvider('apple.com'))),
            ],
          );
        }
        final ref = FirebaseDatabase.instance.ref('users');
        return SignedInView(
          name: user.displayName ?? user.email ?? 'Пользователь',
          email: user.email,
          provider: user.providerData.isNotEmpty ? user.providerData.first.providerId : '',
          // Realtime: onValue присылает новые данные при каждом изменении в БД.
          rows: ref.onValue.map((event) {
            final value = event.snapshot.value;
            if (value is! Map) return <DbRow>[];
            return value.entries.map((e) {
              final m = e.value is Map ? e.value as Map : {};
              return DbRow(
                id: e.key.toString(),
                username: (m['username'] ?? '').toString(),
                extra: (m['created_at'] ?? '').toString(),
              );
            }).toList();
          }),
          onAdd: (text) => ref.push().set({
            'username': text,
            'created_at': DateTime.now().toIso8601String(),
          }),
          onDelete: (id) => ref.child(id).remove(),
          onLogout: () async {
            await fb.FirebaseAuth.instance.signOut();
          },
        );
      },
    );
  }
}

// ======================= ОБЩИЕ ВИДЖЕТЫ =======================

class DbRow {
  final String id;
  final String username;
  final String extra;
  DbRow({required this.id, required this.username, required this.extra});
}

class ProviderButton {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  ProviderButton(this.label, this.icon, this.onTap);
}

void _snack(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class NotConfigured extends StatelessWidget {
  final String service;
  final String secrets;
  const NotConfigured({super.key, required this.service, required this.secrets});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '$service не настроен.\n\nДобавьте в GitHub → Settings → Secrets and variables → Actions:\n$secrets\n\nи перезапустите workflow.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class LoginView extends StatefulWidget {
  final String title;
  final Future<void> Function(String email, String pass, bool signUp) onEmail;
  final List<ProviderButton> providers;
  const LoginView({super.key, required this.title, required this.onEmail, required this.providers});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  Future<void> _submit(bool signUp) async {
    setState(() => _busy = true);
    try {
      await widget.onEmail(_email.text.trim(), _pass.text, signUp);
      if (signUp) _snack(context, 'Аккаунт создан. Если нужно — подтвердите email.');
    } catch (e) {
      _snack(context, 'Ошибка: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              for (final p in widget.providers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    icon: Icon(p.icon),
                    label: Text('Войти через ${p.label}'),
                    onPressed: p.onTap,
                  ),
                ),
              const Divider(height: 32),
              TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
              TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'Пароль')),
              const SizedBox(height: 12),
              FilledButton(onPressed: _busy ? null : () => _submit(false), child: const Text('Войти')),
              TextButton(onPressed: _busy ? null : () => _submit(true), child: const Text('Регистрация')),
            ],
          ),
        ),
      ),
    );
  }
}

/// После входа: имя, список из БД (с сортировкой), удаление для админа, кнопка «Выйти».
class SignedInView extends StatefulWidget {
  final String name;
  final String? email;
  final String provider;
  final Stream<List<DbRow>> rows;
  final Future<void> Function(String text) onAdd;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function() onLogout;

  const SignedInView({
    super.key,
    required this.name,
    required this.email,
    required this.provider,
    required this.rows,
    required this.onAdd,
    required this.onDelete,
    required this.onLogout,
  });

  @override
  State<SignedInView> createState() => _SignedInViewState();
}

class _SignedInViewState extends State<SignedInView> {
  final _text = TextEditingController();
  bool _asc = true;
  late final Stream<List<DbRow>> _rows = widget.rows;

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(widget.email);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text('Привет, ${widget.name}!'),
            subtitle: Text('${widget.email ?? ''}  ${widget.provider}  •  роль: ${admin ? 'admin' : 'user'}'),
            trailing: FilledButton.tonalIcon(
              icon: const Icon(Icons.logout),
              label: const Text('Выйти'),
              onPressed: widget.onLogout,
            ),
          ),
          Row(children: [
            Expanded(child: TextField(controller: _text, decoration: const InputDecoration(labelText: 'Новый username'))),
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: () async {
                if (_text.text.trim().isEmpty) return;
                try {
                  await widget.onAdd(_text.text.trim());
                  _text.clear();
                } catch (e) {
                  if (context.mounted) _snack(context, 'Ошибка: $e');
                }
              },
            ),
          ]),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<DbRow>>(
              stream: _rows,
              builder: (context, snapshot) {
                if (snapshot.hasError) return Center(child: Text('Ошибка БД: ${snapshot.error}'));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final list = [...snapshot.data!]
                  ..sort((a, b) => _asc
                      ? a.username.toLowerCase().compareTo(b.username.toLowerCase())
                      : b.username.toLowerCase().compareTo(a.username.toLowerCase()));
                return SingleChildScrollView(
                  child: DataTable(
                    sortColumnIndex: 0,
                    sortAscending: _asc,
                    columns: [
                      DataColumn(label: const Text('username'), onSort: (_, asc) => setState(() => _asc = asc)),
                      const DataColumn(label: Text('created_at')),
                      const DataColumn(label: Text('')),
                    ],
                    rows: [
                      for (final r in list)
                        DataRow(cells: [
                          DataCell(Text(r.username)),
                          DataCell(Text(r.extra)),
                          DataCell(admin
                              ? IconButton(
                                  icon: const Icon(Icons.delete),
                                  onPressed: () async {
                                    try {
                                      await widget.onDelete(r.id);
                                    } catch (e) {
                                      if (context.mounted) _snack(context, 'Ошибка: $e');
                                    }
                                  },
                                )
                              : const SizedBox()),
                        ]),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

