import 'package:flutter/material.dart';
import '../screens/home_screen.dart';
import 'activation_screen.dart';
import 'license_models.dart';
import 'license_service.dart';

/// Wraps the existing HomeScreen without modifying any inspection workflow.
/// Verifies the offline ECDSA P-256 + Android Keystore license on every app launch.
class LicenseGate extends StatefulWidget {
  const LicenseGate({super.key});

  @override
  State<LicenseGate> createState() => _LicenseGateState();
}

class _LicenseGateState extends State<LicenseGate> {
  bool _checking = true;
  LicenseCheckResult? _result;

  @override
  void initState() {
    super.initState();
    _verify();
  }

  Future<void> _verify() async {
    setState(() => _checking = true);
    final res = await LicenseService.instance.checkStoredLicense();
    if (mounted) {
      setState(() {
        _result = res;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Verifying offline license...'),
            ],
          ),
        ),
      );
    }

    if (_result != null && _result!.valid) {
      return const HomeScreen();
    }

    return ActivationScreen(
      initialError: (_result?.message == 'No license stored.') ? null : _result?.message,
      onActivated: _verify,
    );
  }
}
