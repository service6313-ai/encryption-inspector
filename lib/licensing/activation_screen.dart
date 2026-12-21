import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'license_config.dart';
import 'license_models.dart';
import 'license_service.dart';

class ActivationScreen extends StatefulWidget {
  final String? initialError;
  final LicenseCheckResult? activeLicense;
  final VoidCallback? onActivated;

  const ActivationScreen({
    super.key,
    this.initialError,
    this.activeLicense,
    this.onActivated,
  });

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  DeviceIdentity? _identity;
  final _serialCtrl = TextEditingController();
  final _tokenCtrl = TextEditingController();
  String? _statusMessage;
  bool _isError = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _statusMessage = widget.initialError;
    _isError = widget.initialError != null && widget.initialError!.isNotEmpty;
    _loadIdentity();
  }

  @override
  void dispose() {
    _serialCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadIdentity() async {
    try {
      final id = await LicenseService.instance.getDeviceIdentity();
      if (mounted) setState(() => _identity = id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Keystore initialization error: $e';
          _isError = true;
        });
      }
    }
  }

  String _shareText() {
    final id = _identity;
    if (id == null) return '';
    return 'Ship Tank Photo Inspector — License Request\n'
        'Customer ID: ${id.customerId}\n'
        'Device Fingerprint: ${id.fingerprint}\n'
        'Device Public Key:\n${id.publicKeySpkiB64}';
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label copied.')));
    }
  }

  Future<void> _activate() async {
    final rawInput = _tokenCtrl.text.trim();
    if (rawInput.isEmpty) {
      setState(() {
        _statusMessage = 'Please paste the signed Activation Token (starts with STI1.).';
        _isError = true;
      });
      return;
    }

    // Allow pasting the full WhatsApp message — extract the STI1. token automatically!
    String token = rawInput;
    final match = RegExp(r'STI1\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+').firstMatch(rawInput.replaceAll(RegExp(r'\s+'), ''));
    if (match != null) {
      token = match.group(0)!;
    }

    setState(() {
      _busy = true;
      _statusMessage = null;
    });

    final result = await LicenseService.instance.activateLicense(
      token: token,
      expectedSerial: _serialCtrl.text.trim(),
    );

    if (!mounted) return;
    setState(() {
      _busy = false;
      _statusMessage = result.message;
      _isError = !result.valid;
    });

    if (result.valid) {
      if (widget.onActivated != null) {
        widget.onActivated!();
      } else {
        Navigator.pop(context, true);
      }
    }
  }

  void _showDeviceInfoDialog() {
    final id = _identity;
    if (id == null) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Device Identity Information'),
        content: SingleChildScrollView(
          child: SelectableText(
            'Product: ${LicenseConfig.productName}\n'
            'Customer ID: ${id.customerId}\n'
            'Model: ${id.deviceModel}\n'
            'Android: ${id.androidVersion}\n\n'
            'SHA-256 Fingerprint:\n${id.fingerprint}\n\n'
            'Public Key (SPKI Base64):\n${id.publicKeySpkiB64}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = _identity;
    final active = widget.activeLicense;
    final isViewingActive = active != null && active.valid;

    return Scaffold(
      appBar: AppBar(
        title: Text(isViewingActive ? 'License Status' : 'Offline Activation'),
        actions: [
          if (id != null)
            IconButton(
              icon: const Icon(Icons.info_outline),
              tooltip: 'Device Info',
              onPressed: _showDeviceInfoDialog,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (isViewingActive) ...[
            Card(
              color: const Color(0xFFDCFCE7),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified_user, color: Color(0xFF166534)),
                        SizedBox(width: 8),
                        Text('License Active (Offline Verified)', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF166534), fontSize: 15)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Customer: ${active.customerName} (${active.customerId})'),
                    Text('Serial Key: ${active.serialKey}'),
                    Text('Type: ${active.licenseType}  •  Expiry: ${active.expiryDate}'),
                    Text('License ID: ${active.licenseId}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Step 1: Device Identity Card
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.blueGrey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Step 1 — Send Your Device ID to Owner', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  if (id == null)
                    const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
                  else ...[
                    const Text('Customer ID:', style: TextStyle(fontSize: 11, color: Colors.black54)),
                    SelectableText(
                      id.customerId,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0369A1), letterSpacing: 1),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Fingerprint: ${id.fingerprint.substring(0, id.fingerprint.length > 24 ? 24 : id.fingerprint.length)}...',
                      style: const TextStyle(fontSize: 11, color: Colors.black54),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copyText(id.customerId, 'Customer ID'),
                            icon: const Icon(Icons.copy, size: 16),
                            label: const Text('Copy ID'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => Share.share(_shareText(), subject: 'License Request — ${id.customerId}'),
                            icon: const Icon(Icons.share, size: 16),
                            label: const Text('Share Key'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Step 2: Enter Serial Key & Signed Activation Token
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.blueGrey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Step 2 — Enter Serial Key & Activation Token', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _serialCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Serial Key (optional cross-check)',
                      hintText: 'NILS-XXXX-XXXX-XXXX',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _tokenCtrl,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Signed Activation Token / WhatsApp Message *',
                      hintText: 'Paste STI1.xxxxx.xxxxx token received from owner...',
                    ),
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _isError ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _isError ? const Color(0xFFDC2626) : const Color(0xFF16A34A)),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: TextStyle(
                          color: _isError ? const Color(0xFF991B1B) : const Color(0xFF166534),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _activate,
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.verified_outlined),
                    label: Text(_busy ? 'Verifying Offline...' : 'Activate Offline'),
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '100% Offline Verification • One License = One Device (Android Keystore ECDSA P-256). '
            'Support: ${LicenseConfig.supportEmail}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}
