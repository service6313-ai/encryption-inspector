/// Offline ECDSA P-256 Licensing Configuration.
/// ONLY the owner's PUBLIC verification key is embedded here.
/// The private signing key stays strictly inside the Windows Offline License Manager.
class LicenseConfig {
  static const String productId = 'com.aclassmarine.inspector.ship_tank_inspector';
  static const String productName = 'Ship Tank Photo Inspector';
  static const String ownerPublicKeySpkiB64 =
      'MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEq2NGqCx0JnGmOWE3FTxsJjrVRJZGruDWLLoltzqYZ5e1+awBniX9ole5N4RUR9QmsxPfF0O2wYuMvxCqisVUgg==';
  static const String supportEmail = 'info@aclassmarine.com';
  static const String methodChannelName = 'com.aclassmarine.inspector/licensing';
}
