import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../data/marine_taxonomy.dart';
import '../models/inspection_models.dart';
import '../services/database_service.dart';
import '../services/image_pipeline_service.dart';
import '../widgets/customizable_dropdown.dart';
import 'tank_list_screen.dart';

class ShipDetailsScreen extends StatefulWidget {
  final InspectionReport? existing;
  const ShipDetailsScreen({super.key, this.existing});

  @override
  State<ShipDetailsScreen> createState() => _ShipDetailsScreenState();
}

class _ShipDetailsScreenState extends State<ShipDetailsScreen> {
  final _vesselCtrl = TextEditingController();
  final _imoCtrl = TextEditingController();
  final _clientCtrl = TextEditingController();
  final _portCtrl = TextEditingController();
  final _dateCtrl = TextEditingController();
  final _reportNoCtrl = TextEditingController();
  final _jobNoCtrl = TextEditingController();
  final _inspectorCtrl = TextEditingController();
  final _introLeadCtrl = TextEditingController(text: MarineTaxonomy.defaultIntroLead);
  final _stage1Ctrl = TextEditingController(text: MarineTaxonomy.defaultStageDefinitions[1]);
  final _stage2Ctrl = TextEditingController(text: MarineTaxonomy.defaultStageDefinitions[2]);
  final _stage3Ctrl = TextEditingController(text: MarineTaxonomy.defaultStageDefinitions[3]);
  final _stage4Ctrl = TextEditingController(text: MarineTaxonomy.defaultStageDefinitions[4]);

  String _reportTitle = MarineTaxonomy.reportTitles.first;
  String _shipType = MarineTaxonomy.shipTypes.first;
  String _classSociety = MarineTaxonomy.classSocieties.first;
  String _surveyType = MarineTaxonomy.surveyTypes.first;
  String _meansOfAccess = MarineTaxonomy.meansOfAccess.first;
  String _vesselPhotoPath = '';

  @override
  void initState() {
    super.initState();
    _dateCtrl.text = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final e = widget.existing;
    if (e != null) {
      _reportTitle = e.reportTitle;
      _vesselCtrl.text = e.vesselName;
      _imoCtrl.text = e.imoNumber;
      _vesselPhotoPath = e.vesselPhotoPath;
      _clientCtrl.text = e.clientName;
      _portCtrl.text = e.portLocation;
      _dateCtrl.text = e.inspectionDate;
      _reportNoCtrl.text = e.reportNumber;
      _jobNoCtrl.text = e.jobNumber;
      _inspectorCtrl.text = e.inspectorName;
      _shipType = e.shipType;
      _classSociety = e.classSociety;
      _surveyType = e.surveyType;
      _meansOfAccess = e.meansOfAccess;
      _introLeadCtrl.text = e.introLead;
      _stage1Ctrl.text = e.stage1Def;
      _stage2Ctrl.text = e.stage2Def;
      _stage3Ctrl.text = e.stage3Def;
      _stage4Ctrl.text = e.stage4Def;
    }
  }

  @override
  void dispose() {
    _vesselCtrl.dispose();
    _imoCtrl.dispose();
    _clientCtrl.dispose();
    _portCtrl.dispose();
    _dateCtrl.dispose();
    _reportNoCtrl.dispose();
    _jobNoCtrl.dispose();
    _inspectorCtrl.dispose();
    _introLeadCtrl.dispose();
    _stage1Ctrl.dispose();
    _stage2Ctrl.dispose();
    _stage3Ctrl.dispose();
    _stage4Ctrl.dispose();
    super.dispose();
  }

  InspectionReport _buildModel() => InspectionReport(
        id: widget.existing?.id ?? const Uuid().v4(),
        reportTitle: _reportTitle,
        vesselName: _vesselCtrl.text.trim(),
        imoNumber: _imoCtrl.text.trim(),
        vesselPhotoPath: _vesselPhotoPath,
        shipType: _shipType,
        classSociety: _classSociety,
        surveyType: _surveyType,
        clientName: _clientCtrl.text.trim(),
        portLocation: _portCtrl.text.trim(),
        inspectionDate: _dateCtrl.text.trim(),
        reportNumber: _reportNoCtrl.text.trim(),
        jobNumber: _jobNoCtrl.text.trim(),
        inspectorName: _inspectorCtrl.text.trim(),
        meansOfAccess: _meansOfAccess,
        introLead: _introLeadCtrl.text.trim(),
        stage1Def: _stage1Ctrl.text.trim(),
        stage2Def: _stage2Ctrl.text.trim(),
        stage3Def: _stage3Ctrl.text.trim(),
        stage4Def: _stage4Ctrl.text.trim(),
        supervisorLocked: widget.existing?.supervisorLocked ?? false,
        updatedAt: DateTime.now().toIso8601String(),
      );

  Future<void> _pickVesselPhoto(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 90);
    if (x == null) return;
    final saved = await ImagePipelineService.persistAssetImage(File(x.path), 'vessel');
    if (mounted) setState(() => _vesselPhotoPath = saved);
  }

  Future<void> _saveAndContinue() async {
    if (_vesselCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter Vessel Name')),
      );
      return;
    }
    final model = _buildModel();
    await DatabaseService.instance.upsertInspection(model);
    if (!mounted) return;
    if (widget.existing != null) {
      Navigator.pop(context, model);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => TankListScreen(report: model)),
      );
    }
  }

  Future<void> _autoSaveIfNamed() async {
    if (_vesselCtrl.text.trim().isNotEmpty) {
      await DatabaseService.instance.upsertInspection(_buildModel());
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _vesselPhotoPath.isNotEmpty && File(_vesselPhotoPath).existsSync();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _autoSaveIfNamed();
        if (context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back (Auto-saves draft)',
            onPressed: () async {
              await _autoSaveIfNamed();
              if (context.mounted) Navigator.pop(context);
            },
          ),
          title: Text(widget.existing == null ? 'New Vessel Inspection' : 'Edit Ship Details'),
          actions: [
            TextButton.icon(
              onPressed: _saveAndContinue,
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Vessel Cover Photo Card (Camera OR Gallery)
            Container(
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: hasPhoto
                        ? Image.file(File(_vesselPhotoPath), fit: BoxFit.cover)
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.directions_boat_outlined, size: 42, color: Colors.grey.shade500),
                              const SizedBox(height: 6),
                              Text(
                                'Vessel Cover Photo (Page 1 Banner)',
                                style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Snap from pier or pick from gallery',
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                              ),
                            ],
                          ),
                  ),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickVesselPhoto(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt, size: 18),
                            label: const Text('Camera'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickVesselPhoto(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library, size: 18),
                            label: const Text('Gallery'),
                          ),
                        ),
                        if (hasPhoto) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Remove photo',
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => setState(() => _vesselPhotoPath = ''),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            CustomizableDropdown(
              label: 'Report Title',
              fieldKey: 'report_title',
              masterOptions: MarineTaxonomy.reportTitles,
              value: _reportTitle,
              onChanged: (v) => setState(() => _reportTitle = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _vesselCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Vessel Name *'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _imoCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'IMO No.'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            CustomizableDropdown(
              label: 'Vessel Type',
              fieldKey: 'ship_type',
              masterOptions: MarineTaxonomy.shipTypes,
              value: _shipType,
              onChanged: (v) => setState(() => _shipType = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _clientCtrl,
              decoration: const InputDecoration(labelText: 'Client / Owner'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _portCtrl,
                    decoration: const InputDecoration(labelText: 'Place / Port'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _dateCtrl,
                    decoration: const InputDecoration(labelText: 'Date (dd/mm/yyyy)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _inspectorCtrl,
              decoration: const InputDecoration(labelText: 'Technician / UTM Team'),
            ),
            const SizedBox(height: 12),
            CustomizableDropdown(
              label: 'Class Society',
              fieldKey: 'class_society',
              masterOptions: MarineTaxonomy.classSocieties,
              value: _classSociety,
              onChanged: (v) => setState(() => _classSociety = v),
            ),
            const SizedBox(height: 12),
            CustomizableDropdown(
              label: 'Survey Type',
              fieldKey: 'survey_type',
              masterOptions: MarineTaxonomy.surveyTypes,
              value: _surveyType,
              onChanged: (v) => setState(() => _surveyType = v),
            ),
            const SizedBox(height: 12),
            CustomizableDropdown(
              label: 'Means of Access',
              fieldKey: 'means_of_access',
              masterOptions: MarineTaxonomy.meansOfAccess,
              value: _meansOfAccess,
              onChanged: (v) => setState(() => _meansOfAccess = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _reportNoCtrl,
                    decoration: const InputDecoration(labelText: 'Report No.'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _jobNoCtrl,
                    decoration: const InputDecoration(labelText: 'Job No.'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Collapsible 4-Stage Introduction Accordion (keeps New Inspection fast!)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: ExpansionTile(
                title: const Text(
                  'Report Intro & 4-Stage Definitions',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'Pre-filled with Class standard — tap to customize',
                  style: TextStyle(fontSize: 12),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  TextField(
                    controller: _introLeadCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Introduction Text'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _stage1Ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Stage 1: superficial (Green)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _stage2Ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Stage 2: progressing (Amber)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _stage3Ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Stage 3: excessive (Orange-Red)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _stage4Ctrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Stage 4: wastage (Crimson Red)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saveAndContinue,
              icon: const Icon(Icons.arrow_forward),
              label: Text(widget.existing == null ? 'Save & Open Tanks / Spaces' : 'Save Ship Details'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
