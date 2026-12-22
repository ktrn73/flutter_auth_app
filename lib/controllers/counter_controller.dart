import 'package:get/get.dart';

/// Вариант 1 GetX: контроллер во внешнем файле.
class CounterController extends GetxController {
  var count = 0.obs;

  void increment() {
    print('плюсуем');
    count.value++;
  }
}
