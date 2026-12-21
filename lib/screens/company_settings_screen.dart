import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/inspection_models.dart';
import '../services/database_service.dart';
import '../services/image_pipeline_service.dart';

class CompanySettingsScreen extends StatefulWidget {
  const CompanySettingsScreen({super.key});

  @override
  State<CompanySettingsScreen> createState() => _CompanySettingsScreenState();
}

class _CompanySettingsScreenState extends State<CompanySettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _webCtrl = TextEditingController();
  String _logoPath = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await DatabaseService.instance.getCompanyProfile();
    _nameCtrl.text = p.companyName;
    _addrCtrl.text = p.address;
    _phoneCtrl.text = p.phone;
    _emailCtrl.text = p.email;
    _webCtrl.text = p.website;
    _logoPath = p.logoPath;
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _webCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await DatabaseService.instance.saveCompanyProfile(CompanyProfile(
      companyName: _nameCtrl.text.trim(),
      address: _addrCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      website: _webCtrl.text.trim(),
      logoPath: _logoPath,
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Company branding saved for all future reports')),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Company Report Branding'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _logoPath.isNotEmpty && File(_logoPath).existsSync()
                          ? Image.file(File(_logoPath), fit: BoxFit.contain)
                          : const Icon(Icons.business, size: 32, color: Colors.grey),
                    ),
                    const SizedBox(width: 14),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                        if (picked != null) {
                          final saved = await ImagePipelineService.persistAssetImage(
                              File(picked.path), 'company_logo');
                          if (mounted) setState(() => _logoPath = saved);
                        }
                      },
                      icon: const Icon(Icons.upload),
                      label: const Text('Upload Company Logo'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Company Name')),
                const SizedBox(height: 12),
                TextField(controller: _addrCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Address')),
                const SizedBox(height: 12),
                TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Contact Phone(s)')),
                const SizedBox(height: 12),
                TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 12),
                TextField(controller: _webCtrl, decoration: const InputDecoration(labelText: 'Website')),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save),
                  label: const Text('Save Company Profile'),
                ),
              ],
            ),
    );
  }
}
