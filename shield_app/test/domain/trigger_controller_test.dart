import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/domain/trigger_controller.dart';

void main() {
  late List<String> fired;
  late TriggerController controller;

  void tap() => controller.registerTap(
        onSingle: () => fired.add('single'),
        onDouble: () => fired.add('double'),
        onTriple: () => fired.add('triple'),
      );

  setUp(() {
    fired = [];
    controller = TriggerController();
  });

  test('one tap fires the single action after the 600ms window', () {
    fakeAsync((async) {
      tap();
      async.elapse(const Duration(milliseconds: 599));
      expect(fired, isEmpty);
      async.elapse(const Duration(milliseconds: 1));
      expect(fired, ['single']);
    });
  });

  test('two quick taps fire only the double action', () {
    fakeAsync((async) {
      tap();
      async.elapse(const Duration(milliseconds: 300));
      tap();
      async.elapse(const Duration(milliseconds: 600));
      expect(fired, ['double']);
    });
  });

  test('three or more quick taps fire the triple action', () {
    fakeAsync((async) {
      for (var i = 0; i < 4; i++) {
        tap();
        async.elapse(const Duration(milliseconds: 200));
      }
      async.elapse(const Duration(milliseconds: 600));
      expect(fired, ['triple']);
    });
  });

  test('tap count resets after the window closes', () {
    fakeAsync((async) {
      tap();
      async.elapse(const Duration(milliseconds: 700));
      tap();
      async.elapse(const Duration(milliseconds: 700));
      expect(fired, ['single', 'single']);
    });
  });
}
