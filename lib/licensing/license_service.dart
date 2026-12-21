import 'package:flutter/services.dart';
import 'license_config.dart';
import 'license_models.dart';

/// Thin Dart bridge to the native Android Keystore licensing engine (LicensingChannel.kt).
/// Performs 100% offline ECDSA P-256 signature + device proof-of-possession verification.
class LicenseService {
  LicenseService._();
  static final LicenseService instance = LicenseService._();

  static const MethodChannel _channel = MethodChannel(LicenseConfig.methodChannelName);

  Future<DeviceIdentity> getDeviceIdentity() async {
    final res = await _channel.invokeMapMethod<dynamic, dynamic>('getDeviceIdentity');
    if (res == null) {
      throw Exception('Unable to read Android Keystore device identity.');
    }
    return DeviceIdentity.fromMap(res);
  }

  Future<LicenseCheckResult> checkStoredLicense() async {
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('checkStoredLicense', {
        'ownerPubKeySpkiB64': LicenseConfig.ownerPublicKeySpkiB64,
        'productId': LicenseConfig.productId,
      });
      if (res == null) {
        return const LicenseCheckResult(valid: false, message: 'No license stored.');
      }
      return LicenseCheckResult.fromMap(res);
    } on PlatformException catch (e) {
      return LicenseCheckResult(valid: false, message: e.message ?? 'License check error.');
    }
  }

  Future<LicenseCheckResult> activateLicense({
    required String token,
    String expectedSerial = '',
  }) async {
    try {
      final res = await _channel.invokeMapMethod<dynamic, dynamic>('activateLicense', {
        'token': token.trim(),
        'expectedSerial': expectedSerial.trim().toUpperCase(),
        'ownerPubKeySpkiB64': LicenseConfig.ownerPublicKeySpkiB64,
        'productId': LicenseConfig.productId,
      });
      if (res == null) {
        return const LicenseCheckResult(valid: false, message: 'Activation failed.');
      }
      return LicenseCheckResult.fromMap(res);
    } on PlatformException catch (e) {
      return LicenseCheckResult(valid: false, message: e.message ?? 'Activation error.');
    }
  }

  Future<void> clearStoredLicense() async {
    await _channel.invokeMethod('clearStoredLicense');
  }
}
