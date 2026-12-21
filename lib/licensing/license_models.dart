class DeviceIdentity {
  final String customerId;
  final String fingerprint;
  final String publicKeySpkiB64;
  final String deviceModel;
  final String androidVersion;

  const DeviceIdentity({
    required this.customerId,
    required this.fingerprint,
    required this.publicKeySpkiB64,
    this.deviceModel = '',
    this.androidVersion = '',
  });

  factory DeviceIdentity.fromMap(Map<dynamic, dynamic> m) => DeviceIdentity(
        customerId: (m['customerId'] ?? '') as String,
        fingerprint: (m['fingerprint'] ?? '') as String,
        publicKeySpkiB64: (m['publicKeySpkiB64'] ?? '') as String,
        deviceModel: (m['deviceModel'] ?? '') as String,
        androidVersion: (m['androidVersion'] ?? '') as String,
      );
}

class LicenseCheckResult {
  final bool valid;
  final String message;
  final String licenseId;
  final String serialKey;
  final String customerId;
  final String customerName;
  final String licenseType;
  final String issueDate;
  final String expiryDate;
  final bool clockRollback;

  const LicenseCheckResult({
    required this.valid,
    required this.message,
    this.licenseId = '',
    this.serialKey = '',
    this.customerId = '',
    this.customerName = '',
    this.licenseType = '',
    this.issueDate = '',
    this.expiryDate = '',
    this.clockRollback = false,
  });

  factory LicenseCheckResult.fromMap(Map<dynamic, dynamic> m) => LicenseCheckResult(
        valid: (m['valid'] ?? false) as bool,
        message: (m['message'] ?? 'Unknown licensing state.') as String,
        licenseId: (m['licenseId'] ?? '') as String,
        serialKey: (m['serialKey'] ?? '') as String,
        customerId: (m['customerId'] ?? '') as String,
        customerName: (m['customerName'] ?? '') as String,
        licenseType: (m['licenseType'] ?? '') as String,
        issueDate: (m['issueDate'] ?? '') as String,
        expiryDate: (m['expiryDate'] ?? '') as String,
        clockRollback: (m['clockRollback'] ?? false) as bool,
      );
}
