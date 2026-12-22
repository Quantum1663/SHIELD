import 'package:flutter/foundation.dart';

import '../core/permissions/location_permission.dart';
import 'call_service.dart';
import 'location_service.dart';
import 'sms_service.dart';

/// Everything the safety controller needs from the phone: texting, calling
/// and reading the current location.
///
/// The controller depends on this interface instead of the static services so
/// alert routing can be unit tested without Android.
abstract class AlertGateway {
  const AlertGateway();

  bool get canSendSms;

  Future<void> sendSms({required String number, required String message});

  Future<void> placeCall(String number);

  /// Human-readable location (coordinates and a maps link), or an
  /// explanation of why it isn't available.
  Future<String> resolveLocationText();
}

class DeviceAlertGateway extends AlertGateway {
  const DeviceAlertGateway();

  @override
  bool get canSendSms => SmsService.supportsSilentSend;

  @override
  Future<void> sendSms({required String number, required String message}) {
    return SmsService.sendSOS(number: number, message: message);
  }

  @override
  Future<void> placeCall(String number) => CallService.callEmergency(number);

  @override
  Future<String> resolveLocationText() async {
    if (kIsWeb) {
      return 'Location unavailable on this platform.';
    }
    final permissionGranted = await LocationPermission.request();
    if (!permissionGranted) {
      return 'Location permission denied. Last known location unavailable.';
    }

    final position = await LocationService.getCurrentLocation();
    if (position == null) {
      return 'Location unavailable at the moment.';
    }

    return LocationService.formatLocation(position);
  }
}
