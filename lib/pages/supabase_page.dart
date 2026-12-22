import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config.dart';
import '../widgets/common.dart';

/// Supabase: вход (GitHub / Google / Apple / email) и таблица "Users".
/// Realtime в Supabase: таблица добавлена в публикацию supabase_realtime,
/// а в коде используется .stream(primaryKey: [...]) — он присылает изменения.
class SupabasePage extends StatefulWidget {
  const SupabasePage({super.key});

  @override
  State<SupabasePage> createState() => _SupabasePageState();
}

class _SupabasePageState extends State<SupabasePage> {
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

  // Возвращаемся на тот же адрес GitHub Pages (с маршрутом /supabase)
  String get _redirect => '${Uri.base.origin}${Uri.base.path}';

  Future<void> _oauth(sb.OAuthProvider provider) async {
    try {
      await _client.auth.signInWithOAuth(provider, redirectTo: _redirect);
    } catch (e) {
      if (mounted) showSnack(context, 'Ошибка входа: $e');
    }
  }

  DbRow _row(Map<String, dynamic> r) => DbRow(
        id: r['id'].toString(),
        username: (r['username'] ?? '').toString(),
        createdAt: (r['created_at'] ?? '').toString(),
        hasPassword: (r['password'] ?? '').toString().length > 10,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Supabase')),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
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
    final name = (meta['full_name'] ?? meta['name'] ?? meta['user_name'] ?? user.email ?? 'Пользователь')
        .toString();
    return SignedInView(
      key: ValueKey(user.id),
      name: name,
      email: user.email,
      provider: user.appMetadata['provider']?.toString() ?? '',
      realtime: () => _client
          .from('Users')
          .stream(primaryKey: ['id'])
          .map((list) => list.map(_row).toList()),
      fetchOnce: () async {
        final data = await _client.from('Users').select().order('id');
        return (data as List).map((r) => _row(Map<String, dynamic>.from(r as Map))).toList();
      },
      onAdd: (username, password) async {
        await _client.from('Users').insert({
          'username': username,
          'password': password.isEmpty ? '-' : hashPassword(password),
        });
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
