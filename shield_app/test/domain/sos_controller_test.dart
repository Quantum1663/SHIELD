import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shield_app/features/sos/domain/sos_controller.dart';
import 'package:shield_app/features/sos/domain/sos_state.dart';

void main() {
  test('moves idle -> activating -> active -> idle', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final controller = container.read(sosControllerProvider.notifier);

    expect(container.read(sosControllerProvider), SosStatus.idle);
    controller.activate();
    expect(container.read(sosControllerProvider), SosStatus.activating);
    controller.confirmActive();
    expect(container.read(sosControllerProvider), SosStatus.active);
    controller.reset();
    expect(container.read(sosControllerProvider), SosStatus.idle);
  });
}
