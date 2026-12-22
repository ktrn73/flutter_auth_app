import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../controllers/http_poll_controller.dart';

/// Функция с типом Future<String>: «фейковая работа» — просто ждём 3 секунды.
Future<String> fakeWork() async {
  await Future.delayed(const Duration(seconds: 3));
  return 'Готово! Прошло 3 секунды (${DateTime.now().toIso8601String().substring(11, 19)})';
}

/// HTTP-запрос за картинкой: httpbin.org возвращает PNG-байты.
Future<Uint8List> loadImage() async {
  final r = await http.get(Uri.parse('https://httpbin.org/image/png'));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  return r.bodyBytes;
}

/// HTTP-запрос за JSON: разбираем и показываем списком.
Future<List<Map<String, dynamic>>> loadSlides() async {
  final r = await http.get(Uri.parse('https://httpbin.org/json'));
  if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
  final json = jsonDecode(r.body) as Map<String, dynamic>;
  final slides = (json['slideshow']['slides'] as List).cast<Map<String, dynamic>>();
  return slides;
}

class HttpPage extends StatefulWidget {
  const HttpPage({super.key});

  @override
  State<HttpPage> createState() => _HttpPageState();
}

class _HttpPageState extends State<HttpPage> {
  late Future<String> _fake = fakeWork();
  late final Future<Uint8List> _image = loadImage();
  late final Future<List<Map<String, dynamic>>> _slides = loadSlides();
  final HttpPollController poll = Get.put(HttpPollController());

  @override
  void dispose() {
    Get.delete<HttpPollController>();
    super.dispose();
  }

  Widget _section(String title, Widget child) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('HTTP, FutureBuilder, GetX')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        _section(
          '1. FutureBuilder + Future<String> (ожидание 3 с через Future.delayed)',
          FutureBuilder<String>(
            future: _fake,
            builder: (context, snapshot) {
              // snapshot — «снимок» состояния Future: ждём / есть данные / ошибка
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Row(children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 12),
                  Text('snapshot.connectionState = waiting...'),
                ]);
              }
              if (snapshot.hasError) return Text('Ошибка: ${snapshot.error}');
              return Row(children: [
                Expanded(child: Text(snapshot.data ?? '')),
                TextButton(
                    onPressed: () => setState(() => _fake = fakeWork()),
                    child: const Text('Ещё раз')),
              ]);
            },
          ),
        ),
        _section(
          '2. GetX: запрос к httpbin.org раз в 20 секунд (Obx обновляется сам)',
          Obx(() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Запросов отправлено: ${poll.requests.value}'),
                Text('Ваш IP (origin): ${poll.origin.value}'),
                Text('Случайный uuid: ${poll.uuid.value}'),
                Text('Последний ответ: ${poll.lastTime.value}'),
                if (poll.error.value.isNotEmpty) Text('Ошибка: ${poll.error.value}'),
              ])),
        ),
        _section(
          '3. Картинка по HTTP (Image.memory из байтов ответа)',
          FutureBuilder<Uint8List>(
            future: _image,
            builder: (context, s) => s.hasData
                ? Image.memory(s.data!, height: 120)
                : s.hasError
                    ? Text('Ошибка: ${s.error}')
                    : const LinearProgressIndicator(),
          ),
        ),
        _section(
          '4. JSON → список (httpbin.org/json)',
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _slides,
            builder: (context, s) {
              if (s.hasError) return Text('Ошибка: ${s.error}');
              if (!s.hasData) return const LinearProgressIndicator();
              return Column(children: [
                for (final slide in s.data!)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.slideshow),
                    title: Text(slide['title'].toString()),
                    subtitle: Text('type: ${slide['type']}'),
                  ),
              ]);
            },
          ),
        ),
        _section(
          '5. Картинки: из сети (Image.network) и из assets (Image.asset)',
          Wrap(spacing: 12, children: [
            Image.network('https://httpbin.org/image/jpeg', height: 100),
            Image.asset('assets/icon.png', height: 100),
            const FlutterLogo(size: 100),
          ]),
        ),
      ]),
    );
  }
}
