import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../widgets/common.dart';
import 'firebase_page.dart';

/// Firestore (в отличие от Realtime DB — документы и коллекции).
///  • users — заполняется автоматически при входе (см. recordFirebaseLogin);
///  • posts — пользователь загружает текст и картинку.
/// Картинка хранится прямо в документе в base64 (до ~500 КБ):
/// Firebase Storage на бесплатном тарифе Spark теперь недоступен.
class FirestorePage extends StatelessWidget {
  const FirestorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Firestore')),
      body: !firebaseReady
          ? firebaseNotConfigured()
          : StreamBuilder<fb.User?>(
              stream: fb.FirebaseAuth.instance.authStateChanges(),
              builder: (context, snap) {
                final user = snap.data;
                if (user == null) return firebaseLogin(context, 'Войдите, чтобы открыть Firestore');
                recordFirebaseLogin(user);
                return _FirestoreBody(user: user);
              },
            ),
    );
  }
}

class _FirestoreBody extends StatefulWidget {
  final fb.User user;
  const _FirestoreBody({required this.user});

  @override
  State<_FirestoreBody> createState() => _FirestoreBodyState();
}

class _FirestoreBodyState extends State<_FirestoreBody> {
  final _text = TextEditingController();
  Uint8List? _image;
  bool _saving = false;

  CollectionReference<Map<String, dynamic>> get _posts =>
      FirebaseFirestore.instance.collection('posts');
  CollectionReference<Map<String, dynamic>> get _users =>
      FirebaseFirestore.instance.collection('users');

  Future<void> _pick() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 70);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 500 * 1024) {
      if (mounted) showSnack(context, 'Картинка больше 500 КБ — выберите поменьше');
      return;
    }
    setState(() => _image = bytes);
  }

  Future<void> _save() async {
    if (_text.text.trim().isEmpty && _image == null) return;
    setState(() => _saving = true);
    try {
      await _posts.add({
        'text': _text.text.trim(),
        'image': _image == null ? null : base64Encode(_image!),
        'author': widget.user.email ?? widget.user.uid,
        'uid': widget.user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _text.clear();
      setState(() => _image = null);
    } catch (e) {
      if (mounted) showSnack(context, 'Ошибка: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final admin = isAdmin(widget.user.email);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Expanded(
            child: Text('Вы: ${widget.user.email ?? widget.user.uid}  •  роль: ${admin ? 'admin' : 'user'}'),
          ),
          TextButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Выйти'),
            onPressed: () => fb.FirebaseAuth.instance.signOut(),
          ),
        ]),
        const SizedBox(height: 8),
        Text('Новая запись', style: Theme.of(context).textTheme.titleMedium),
        TextField(controller: _text, decoration: const InputDecoration(labelText: 'Текст')),
        const SizedBox(height: 8),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OutlinedButton.icon(
              icon: const Icon(Icons.image), label: const Text('Выбрать картинку'), onPressed: _pick),
          if (_image != null) Image.memory(_image!, height: 60),
          FilledButton.icon(
              icon: const Icon(Icons.cloud_upload),
              label: const Text('Загрузить в Firestore'),
              onPressed: _saving ? null : _save),
        ]),
        const Divider(height: 32),
        Text('Записи (posts) — обновляются в реальном времени',
            style: Theme.of(context).textTheme.titleMedium),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _posts.orderBy('createdAt', descending: true).limit(50).snapshots(),
          builder: (context, snap) {
            if (snap.hasError) return Text('Ошибка: ${snap.error}');
            if (!snap.hasData) return const LinearProgressIndicator();
            final docs = snap.data!.docs;
            if (docs.isEmpty) return const Text('Пока пусто');
            return Column(children: [
              for (final d in docs)
                Card(
                  child: ListTile(
                    leading: d.data()['image'] is String
                        ? Image.memory(base64Decode(d.data()['image'] as String),
                            width: 56, height: 56, fit: BoxFit.cover)
                        : const Icon(Icons.notes),
                    title: Text((d.data()['text'] ?? '').toString()),
                    subtitle: Text((d.data()['author'] ?? '').toString()),
                    trailing: admin || d.data()['uid'] == widget.user.uid
                        ? IconButton(icon: const Icon(Icons.delete), onPressed: () => d.reference.delete())
                        : null,
                  ),
                ),
            ]);
          },
        ),
        const Divider(height: 32),
        Text('Пользователи (users) — создаются при первом входе',
            style: Theme.of(context).textTheme.titleMedium),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _users.snapshots(),
          builder: (context, snap) {
            if (snap.hasError) return Text('Ошибка: ${snap.error}');
            if (!snap.hasData) return const LinearProgressIndicator();
            return Column(children: [
              Text('Всего: ${snap.data!.size}'),
              for (final d in snap.data!.docs)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.person_outline),
                  title: Text((d.data()['name'] ?? d.id).toString()),
                  subtitle: Text('${d.data()['provider'] ?? ''} • входов: ${d.data()['loginCount'] ?? 1}'),
                ),
            ]);
          },
        ),
      ],
    );
  }
}
