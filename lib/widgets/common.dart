import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../config.dart';

/// Пароль в БД храним не открытым текстом, а как SHA-256.
String hashPassword(String password) =>
    sha256.convert(utf8.encode(password)).toString();

void showSnack(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

class DbRow {
  final String id;
  final String username;
  final String createdAt;
  final bool hasPassword;
  DbRow({
    required this.id,
    required this.username,
    required this.createdAt,
    this.hasPassword = false,
  });
}

class ProviderButton {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  ProviderButton(this.label, this.icon, this.onTap);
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

/// Экран входа: кнопки провайдеров + email/пароль.
class LoginView extends StatefulWidget {
  final String title;
  final Future<void> Function(String email, String pass, bool signUp) onEmail;
  final List<ProviderButton> providers;
  const LoginView(
      {super.key, required this.title, required this.onEmail, required this.providers});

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
      if (signUp && mounted) showSnack(context, 'Аккаунт создан.');
    } catch (e) {
      if (mounted) showSnack(context, 'Ошибка: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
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
              Text(widget.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center),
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
              TextField(
                  controller: _email,
                  decoration: const InputDecoration(labelText: 'Email')),
              TextField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Пароль')),
              const SizedBox(height: 12),
              FilledButton(
                  onPressed: _busy ? null : () => _submit(false),
                  child: const Text('Войти')),
              TextButton(
                  onPressed: _busy ? null : () => _submit(true),
                  child: const Text('Регистрация')),
            ],
          ),
        ),
      ),
    );
  }
}

/// После входа: имя, роль, кнопка «Выйти», форма добавления (username + пароль),
/// таблица с сортировкой, удаление для admin и переключатель Realtime:
///  • Realtime выключен — select один раз + кнопка «Обновить» (Fetch);
///  • Realtime включён — подписка на изменения «в прямом эфире».
class SignedInView extends StatefulWidget {
  final String name;
  final String? email;
  final String provider;
  final Stream<List<DbRow>> Function() realtime;
  final Future<List<DbRow>> Function() fetchOnce;
  final Future<void> Function(String username, String password) onAdd;
  final Future<void> Function(String id) onDelete;
  final Future<void> Function() onLogout;

  const SignedInView({
    super.key,
    required this.name,
    required this.email,
    required this.provider,
    required this.realtime,
    required this.fetchOnce,
    required this.onAdd,
    required this.onDelete,
    required this.onLogout,
  });

  @override
  State<SignedInView> createState() => _SignedInViewState();
}

class _SignedInViewState extends State<SignedInView> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  StreamSubscription<List<DbRow>>? _sub;
  List<DbRow> _rows = [];
  bool _realtime = true;
  bool _loading = true;
  String? _error;
  int _sortColumn = 0;
  bool _asc = true;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _sub?.cancel();
    setState(() => _loading = true);
    _sub = widget.realtime().listen(
      (rows) => setState(() {
        _rows = rows;
        _loading = false;
        _error = null;
      }),
      onError: (Object e) => setState(() {
        _loading = false;
        _error = '$e';
      }),
    );
  }

  Future<void> _fetch() async {
    setState(() => _loading = true);
    try {
      final rows = await widget.fetchOnce();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggleRealtime(bool value) {
    setState(() => _realtime = value);
    if (value) {
      _subscribe();
    } else {
      _sub?.cancel();
      _sub = null;
      _fetch();
    }
  }

  Future<void> _add() async {
    final u = _username.text.trim();
    if (u.isEmpty) return;
    try {
      await widget.onAdd(u, _password.text);
      _username.clear();
      _password.clear();
      if (!_realtime) await _fetch();
    } catch (e) {
      if (mounted) showSnack(context, 'Ошибка: $e');
    }
  }

  Future<void> _delete(String id) async {
    try {
      await widget.onDelete(id);
      if (!_realtime) await _fetch();
    } catch (e) {
      if (mounted) showSnack(context, 'Ошибка: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  List<DbRow> get _sorted {
    final list = [..._rows];
    int cmp(DbRow a, DbRow b) => _sortColumn == 0
        ? a.username.toLowerCase().compareTo(b.username.toLowerCase())
        : a.createdAt.compareTo(b.createdAt);
    list.sort((a, b) => _asc ? cmp(a, b) : cmp(b, a));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(widget.email);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text('Привет, ${widget.name}!'),
          subtitle: Text(
              '${widget.email ?? ''}  ${widget.provider}  •  роль: ${admin ? 'admin' : 'user'}'),
          trailing: FilledButton.tonalIcon(
            icon: const Icon(Icons.logout),
            label: const Text('Выйти'),
            onPressed: widget.onLogout,
          ),
        ),
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Switch(value: _realtime, onChanged: _toggleRealtime),
              const Text('Realtime'),
            ]),
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Обновить (Fetch)'),
              onPressed: _realtime || _loading ? null : _fetch,
            ),
          ],
        ),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: _username,
                  decoration: const InputDecoration(labelText: 'Новый username'))),
          const SizedBox(width: 8),
          Expanded(
              child: TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Пароль'))),
          IconButton(icon: const Icon(Icons.add), onPressed: _add),
        ]),
        const SizedBox(height: 8),
        if (_error != null)
          Text('Ошибка БД: $_error',
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (_loading)
          const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()))
        else if (_rows.isEmpty)
          const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Список пуст — добавьте запись')))
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              sortColumnIndex: _sortColumn,
              sortAscending: _asc,
              columns: [
                DataColumn(
                    label: const Text('username'),
                    onSort: (i, asc) => setState(() {
                          _sortColumn = i;
                          _asc = asc;
                        })),
                DataColumn(
                    label: const Text('created_at'),
                    onSort: (i, asc) => setState(() {
                          _sortColumn = i;
                          _asc = asc;
                        })),
                const DataColumn(label: Text('пароль')),
                const DataColumn(label: Text('')),
              ],
              rows: [
                for (final r in _sorted)
                  DataRow(cells: [
                    DataCell(Text(r.username)),
                    DataCell(Text(r.createdAt)),
                    DataCell(Text(r.hasPassword ? 'sha256' : '—')),
                    DataCell(admin
                        ? IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => _delete(r.id))
                        : const SizedBox()),
                  ]),
              ],
            ),
          ),
      ],
    );
  }
}
