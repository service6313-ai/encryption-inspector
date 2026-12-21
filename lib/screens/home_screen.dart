import 'package:flutter/material.dart';
import '../models/inspection_models.dart';
import '../licensing/activation_screen.dart';
import '../licensing/license_service.dart';
import '../services/database_service.dart';
import 'company_settings_screen.dart';
import 'ship_details_screen.dart';
import 'tank_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<InspectionReport> _reports = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final list = await DatabaseService.instance.getAllInspections();
    if (mounted) {
      setState(() {
        _reports = list;
        _loading = false;
      });
    }
  }

  Future<void> _confirmDelete(InspectionReport r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Inspection Draft?'),
        content: Text('Delete "${r.vesselName}" and all its tanks/photos permanently?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await DatabaseService.instance.deleteInspection(r.id);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ship Photo Inspections'),
        actions: [
          IconButton(
            icon: const Icon(Icons.verified_user_outlined),
            tooltip: 'License Status',
            onPressed: () async {
              final info = await LicenseService.instance.checkStoredLicense();
              if (!mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ActivationScreen(activeLicense: info)),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.business_outlined),
            tooltip: 'Company Branding',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CompanySettingsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Drafts',
            onPressed: _refresh,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _reports.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No offline drafts yet.\nTap + New Inspection to start a vessel survey.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: _reports.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, i) {
                    final r = _reports[i];
                    return ListTile(
                      title: Text(r.vesselName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${r.shipType} • ${r.classSociety.split(' - ').first} • ${r.inspectionDate}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (r.supervisorLocked)
                            const Icon(Icons.verified_user, color: Color(0xFF16A34A), size: 20),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            tooltip: 'Edit Ship Details',
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => ShipDetailsScreen(existing: r)),
                              );
                              _refresh();
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20, color: Color(0xFFDC2626)),
                            tooltip: 'Delete Draft',
                            onPressed: () => _confirmDelete(r),
                          ),
                        ],
                      ),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => TankListScreen(report: r)),
                        );
                        _refresh();
                      },
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ShipDetailsScreen()),
          );
          _refresh();
        },
        icon: const Icon(Icons.add),
        label: const Text('New Inspection'),
      ),
    );
  }
}
