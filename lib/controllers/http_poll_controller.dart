import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

/// Rx-контроллер GetX: раз в 20 секунд отправляет HTTP-запрос к httpbin.org.
/// Поля .obs меняются асинхронно, и виджеты внутри Obx(() => ...) перерисовываются сами.
class HttpPollController extends GetxController {
  final requests = 0.obs;
  final origin = ''.obs;
  final lastTime = ''.obs;
  final uuid = ''.obs;
  final error = ''.obs;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    poll();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => poll());
  }

  Future<void> poll() async {
    try {
      final r1 = await http.get(Uri.parse('https://httpbin.org/get'));
      final r2 = await http.get(Uri.parse('https://httpbin.org/uuid'));
      final json = jsonDecode(r1.body) as Map<String, dynamic>;
      origin.value = (json['origin'] ?? '').toString();
      uuid.value = (jsonDecode(r2.body) as Map<String, dynamic>)['uuid'].toString();
      lastTime.value = DateTime.now().toIso8601String().substring(11, 19);
      requests.value++;
      error.value = '';
    } catch (e) {
      error.value = '$e';
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }
}
