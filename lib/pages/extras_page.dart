import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../controllers/counter_controller.dart';
import '../notify/notify.dart';
import '../widgets/common.dart';

/// Вариант 2 GetX: без контроллера, «obs»-переменная прямо в файле.
final likes = 0.obs;

class ExtrasPage extends StatelessWidget {
  const ExtrasPage({super.key});

  @override
  Widget build(BuildContext context) {
    final counter = Get.put(CounterController());
    Widget section(String title, Widget child) => Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              child,
            ]),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('GetX, shared_preferences, GlitchTip')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        // StatelessWidget, но обновляется: виджет обёрнут в Obx(() => ...)
        section(
          'GetX, вариант 1: GetxController во внешнем файле',
          Row(children: [
            Obx(() => Text('count = ${counter.count.value}', style: const TextStyle(fontSize: 20))),
            const SizedBox(width: 16),
            FilledButton(onPressed: counter.increment, child: const Text('+1')),
          ]),
        ),
        section(
          'GetX, вариант 2: переменная .obs прямо в файле',
          Row(children: [
            Obx(() => Text('likes = ${likes.value}', style: const TextStyle(fontSize: 20))),
            const SizedBox(width: 16),
            FilledButton.tonal(onPressed: () => likes.value++, child: const Text('👍')),
          ]),
        ),
        section('shared_preferences — аналог cookies', const _PrefsDemo()),
        section(
          'Локальное уведомление в браузер',
          FilledButton.icon(
            icon: const Icon(Icons.notifications),
            label: const Text('Показать уведомление'),
            onPressed: () async {
              final r = await showBrowserNotification(
                  'Flutter Auth App', 'Локальное уведомление из Flutter (Notification API)');
              if (context.mounted) showSnack(context, r);
            },
          ),
        ),
        section(
          'GlitchTip (мониторинг ошибок, Sentry SDK)',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(glitchtipDsn.isEmpty
                ? 'DSN не задан: добавьте секрет GLITCHTIP_DSN и пересоберите.'
                : 'Подключено. Ошибки уходят в GlitchTip → Issues.'),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton(
                onPressed: () async {
                  await Sentry.captureException(
                    Exception('Тестовая ошибка из Flutter (${DateTime.now()})'),
                    stackTrace: StackTrace.current,
                  );
                  await Sentry.captureMessage('Тестовое сообщение из Flutter');
                  if (context.mounted) showSnack(context, 'Отправлено в GlitchTip');
                },
                child: const Text('Отправить тестовую ошибку'),
              ),
              OutlinedButton(
                onPressed: () => throw StateError('Необработанная ошибка для GlitchTip'),
                child: const Text('Выбросить необработанную ошибку'),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _PrefsDemo extends StatefulWidget {
  const _PrefsDemo();

  @override
  State<_PrefsDemo> createState() => _PrefsDemoState();
}

class _PrefsDemoState extends State<_PrefsDemo> {
  final _name = TextEditingController();
  int _visits = 0;
  String _saved = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final visits = (prefs.getInt('visits') ?? 0) + 1;
    await prefs.setInt('visits', visits);
    if (!mounted) return;
    setState(() {
      _visits = visits;
      _saved = prefs.getString('name') ?? '';
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('name', _name.text.trim());
    setState(() => _saved = _name.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Вы открывали этот экран: $_visits раз (хранится в браузере)'),
      Text('Сохранённое имя: ${_saved.isEmpty ? '—' : _saved}'),
      Row(children: [
        Expanded(child: TextField(controller: _name, decoration: const InputDecoration(labelText: 'Имя'))),
        TextButton(onPressed: _save, child: const Text('Сохранить')),
      ]),
    ]);
  }
}
