import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../widgets/common.dart';

/// Что происходит при входе: в первый раз Firebase создаёт пользователя
/// в Authentication → Users, а мы заводим документ users/{uid} в Firestore.
/// При следующих входах обновляются lastLogin и счётчик loginCount.
final _recorded = <String>{};

Future<void> recordFirebaseLogin(fb.User user) async {
  if (!_recorded.add(user.uid)) return;
  try {
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final snap = await ref.get();
    final data = {
      'email': user.email,
      'name': user.displayName ?? user.email,
      'provider': user.providerData.isNotEmpty ? user.providerData.first.providerId : 'password',
      'lastLogin': FieldValue.serverTimestamp(),
    };
    if (snap.exists) {
      await ref.update({...data, 'loginCount': FieldValue.increment(1)});
    } else {
      await ref.set({...data, 'createdAt': FieldValue.serverTimestamp(), 'loginCount': 1});
    }
  } catch (e) {
    debugPrint('Firestore users write error: $e');
  }
}

Widget firebaseNotConfigured() => const NotConfigured(
    service: 'Firebase',
    secrets: 'FIREBASE_API_KEY, FIREBASE_AUTH_DOMAIN, FIREBASE_PROJECT_ID, '
        'FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID, FIREBASE_DATABASE_URL');

/// Экран входа Firebase, переиспользуется на страницах Firestore и Push.
Widget firebaseLogin(BuildContext context, String title) {
  Future<void> popup(fb.AuthProvider provider) async {
    try {
      await fb.FirebaseAuth.instance.signInWithPopup(provider);
    } catch (e) {
      if (context.mounted) showSnack(context, 'Ошибка входа: $e');
    }
  }

  return LoginView(
    title: title,
    onEmail: (email, pass, signUp) async {
      final auth = fb.FirebaseAuth.instance;
      if (signUp) {
        await auth.createUserWithEmailAndPassword(email: email, password: pass);
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: pass);
      }
    },
    providers: [
      ProviderButton('GitHub', Icons.code, () => popup(fb.GithubAuthProvider())),
      ProviderButton('Google (Gmail)', Icons.mail, () => popup(fb.GoogleAuthProvider())),
      ProviderButton('Apple', Icons.apple, () => popup(fb.OAuthProvider('apple.com'))),
    ],
  );
}

/// Firebase Realtime Database: узел users.
/// Realtime — подписка onValue, без realtime — разовый get().
class FirebasePage extends StatelessWidget {
  const FirebasePage({super.key});

  static List<DbRow> _rows(Object? value) {
    if (value is! Map) return <DbRow>[];
    return value.entries.map((e) {
      final m = e.value is Map ? e.value as Map : {};
      return DbRow(
        id: e.key.toString(),
        username: (m['username'] ?? '').toString(),
        createdAt: (m['created_at'] ?? '').toString(),
        hasPassword: (m['password'] ?? '').toString().length > 10,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Firebase Realtime Database')),
      body: !firebaseReady
          ? firebaseNotConfigured()
          : StreamBuilder<fb.User?>(
              stream: fb.FirebaseAuth.instance.authStateChanges(),
              builder: (context, snapshot) {
                final user = snapshot.data;
                if (user == null) return firebaseLogin(context, 'Вход через Firebase');
                recordFirebaseLogin(user);
                final ref = FirebaseDatabase.instance.ref('users');
                return SignedInView(
                  key: ValueKey(user.uid),
                  name: user.displayName ?? user.email ?? 'Пользователь',
                  email: user.email,
                  provider: user.providerData.isNotEmpty ? user.providerData.first.providerId : '',
                  realtime: () => ref.onValue.map((event) => _rows(event.snapshot.value)),
                  fetchOnce: () async => _rows((await ref.get()).value),
                  onAdd: (username, password) async {
                    await ref.push().set({
                      'username': username,
                      'password': password.isEmpty ? '-' : hashPassword(password),
                      'created_at': DateTime.now().toIso8601String(),
                    });
                  },
                  onDelete: (id) async {
                    await ref.child(id).remove();
                  },
                  onLogout: () async {
                    await fb.FirebaseAuth.instance.signOut();
                  },
                );
              },
            ),
    );
  }
}
