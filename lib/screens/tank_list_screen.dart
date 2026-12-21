import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../data/marine_taxonomy.dart';
import '../models/inspection_models.dart';
import '../services/database_service.dart';
import '../services/docx_export_service.dart';
import '../services/image_pipeline_service.dart';
import '../services/pdf_export_service.dart';
import '../widgets/customizable_dropdown.dart';
import 'annotation_editor_screen.dart';
import 'photo_capture_screen.dart';
import 'ship_details_screen.dart';

class TankListScreen extends StatefulWidget {
  final InspectionReport report;
  const TankListScreen({super.key, required this.report});

  @override
  State<TankListScreen> createState() => _TankListScreenState();
}

class _TankListScreenState extends State<TankListScreen> {
  late InspectionReport _report;
  List<TankSection> _tanks = [];
  Map<String, List<PhotoEntry>> _photosByTank = {};
  bool _busy = false;
  String _busyMessage = '';

  @override
  void initState() {
    super.initState();
    _report = widget.report;
    _load();
  }

  Future<void> _load() async {
    final tanks = await DatabaseService.instance.getTanksForInspection(_report.id);
    final map = <String, List<PhotoEntry>>{};
    for (final t in tanks) {
      map[t.id] = await DatabaseService.instance.getPhotosForTank(t.id);
    }
    if (mounted) {
      setState(() {
        _tanks = tanks;
        _photosByTank = map;
      });
    }
  }

  Future<void> _addOrEditTankDialog({TankSection? existing}) async {
    String spaceType = existing?.spaceType ?? MarineTaxonomy.spaceTankTypes.first;
    String tankNum = existing?.tankNumber ?? '1';
    String side = existing?.side ?? 'PORT';
    final dateCtrl = TextEditingController(
      text: existing?.inspectionDate ?? DateFormat('dd/MM/yyyy').format(DateTime.now()),
    );
    final frameCtrl = TextEditingController(text: existing?.frameBounds ?? '');

    String buildPreview() {
      final parts = <String>[spaceType];
      if (tankNum.isNotEmpty && tankNum != '-') parts.add(tankNum);
      if (side.isNotEmpty && side != '-') parts.add(side);
      return parts.join(' ').toUpperCase();
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final isSingle = MarineTaxonomy.singleSpaces.contains(spaceType);
          return AlertDialog(
            title: Text(existing == null ? 'Add Space / Tank' : 'Edit Space / Tank'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Live Header Preview Banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFC7D7F2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF1E3A8A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Report Header Preview:', style: TextStyle(fontSize: 10, color: Color(0xFF1E3A8A))),
                        Text(
                          buildPreview(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E3A8A)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  CustomizableDropdown(
                    label: 'Space / Tank Type',
                    fieldKey: 'space_tank_type',
                    masterOptions: MarineTaxonomy.spaceTankTypes,
                    value: spaceType,
                    onChanged: (v) => setD(() {
                      spaceType = v;
                      if (MarineTaxonomy.singleSpaces.contains(v)) {
                        tankNum = '-';
                        side = '-';
                      } else if (tankNum == '-') {
                        tankNum = '1';
                        side = 'PORT';
                      }
                    }),
                  ),
                  if (!isSingle) ...[
                    const SizedBox(height: 10),
                    CustomizableDropdown(
                      label: 'Number (1–12 or Custom)',
                      fieldKey: 'tank_number',
                      masterOptions: MarineTaxonomy.tankNumbers,
                      value: tankNum,
                      onChanged: (v) => setD(() => tankNum = v),
                    ),
                    const SizedBox(height: 10),
                    CustomizableDropdown(
                      label: 'Side (PORT / STBD / CENTRE)',
                      fieldKey: 'tank_side',
                      masterOptions: MarineTaxonomy.tankSides,
                      value: side,
                      onChanged: (v) => setD(() => side = v),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: dateCtrl,
                    decoration: const InputDecoration(labelText: 'Tank Date (dd/mm/yyyy)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: frameCtrl,
                    decoration: const InputDecoration(labelText: 'Frame Range (optional, e.g. FR 40-75)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                onPressed: () async {
                  final model = TankSection(
                    id: existing?.id ?? const Uuid().v4(),
                    inspectionId: _report.id,
                    spaceType: spaceType,
                    tankNumber: tankNum,
                    side: side,
                    inspectionDate: dateCtrl.text.trim(),
                    frameBounds: frameCtrl.text.trim(),
                    sortOrder: existing?.sortOrder ?? (_tanks.length + 1),
                  );
                  await DatabaseService.instance.upsertTank(model);
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _captureForTank(TankSection tank) async {
    final result = await Navigator.push<ProcessedSquarePhoto>(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoCaptureScreen(inspectionId: _report.id, tankTitle: tank.displayName),
      ),
    );
    if (result == null || !mounted) return;
    final nextOrder = (_photosByTank[tank.id]?.length ?? 0) + 1;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnnotationEditorScreen(
          report: _report,
          tank: tank,
          newPhotoId: const Uuid().v4(),
          newRawPath: result.rawPath,
          newThumbPath: result.thumbPath,
          sortOrder: nextOrder,
        ),
      ),
    );
    await _load();
  }

  Future<void> _batchImportGallery(TankSection tank) async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 92);
    if (picked.isEmpty || !mounted) return;

    setState(() {
      _busy = true;
      _busyMessage = 'Importing ${picked.length} photos...';
    });

    try {
      int order = (_photosByTank[tank.id]?.length ?? 0) + 1;
      for (final x in picked) {
        final pid = const Uuid().v4();
        final processed = await ImagePipelineService.ingestSquarePhoto(
          sourceFile: File(x.path),
          inspectionId: _report.id,
          photoId: pid,
        );
        final entry = PhotoEntry(
          id: pid,
          tankId: tank.id,
          sortOrder: order++,
          rawImagePath: processed.rawPath,
          thumbImagePath: processed.thumbPath,
          structuralMember: MarineTaxonomy.coreStructuralMembers.first,
          memberNumber: '',
          optionalElement: '-',
          finding: MarineTaxonomy.findings.first,
          qualityStage: 2,
          remarks: PhotoEntry.buildCaption(
            member: MarineTaxonomy.coreStructuralMembers.first,
            number: '',
            optionalPart: '-',
            finding: MarineTaxonomy.findings.first,
          ),
          annotations: const [],
          capturedAt: DateTime.now().toIso8601String(),
        );
        await DatabaseService.instance.upsertPhoto(entry);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported ${picked.length} photos into ${tank.displayName}. Tap any photo to tag/annotate.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Import failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  Future<void> _openExportSheet() async {
    bool isDocx = true;
    ExportQualityProfile profile = ExportQualityProfile.classStandard1080;
    ReportGridMode gridMode = ReportGridMode.grid2x3Wide;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Export Inspection Report', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Word (.docx)'), icon: Icon(Icons.description)),
                  ButtonSegment(value: false, label: Text('PDF (.pdf)'), icon: Icon(Icons.picture_as_pdf)),
                ],
                selected: {isDocx},
                onSelectionChanged: (s) => setS(() => isDocx = s.first),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<ReportGridMode>(
                value: gridMode,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Photo Grid & Aspect Ratio'),
                items: ReportGridMode.values
                    .map((g) => DropdownMenuItem(value: g, child: Text(g.label, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) => setS(() => gridMode = v!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ExportQualityProfile>(
                value: profile,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Image Quality & File Size'),
                items: ExportQualityProfile.values
                    .map((q) => DropdownMenuItem(value: q, child: Text(q.label, overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) => setS(() => profile = v!),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.download),
                label: Text(isDocx ? 'Generate & Share Word (.docx)' : 'Generate & Share PDF (.pdf)'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _busyMessage = isDocx ? 'Generating Word (.docx) report...' : 'Generating PDF report...';
    });

    try {
      final file = isDocx
          ? await DocxExportService.generateReportDocx(report: _report, profile: profile, gridMode: gridMode)
          : await PdfExportService.generateReportPdf(report: _report, profile: profile, gridMode: gridMode);
      await Share.shareXFiles([XFile(file.path)], text: '${_report.vesselName} — ${_report.reportTitle}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Inspections',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_report.vesselName, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final updated = await Navigator.push<InspectionReport>(
                context,
                MaterialPageRoute(builder: (_) => ShipDetailsScreen(existing: _report)),
              );
              if (updated != null && mounted) setState(() => _report = updated);
            },
            icon: const Icon(Icons.directions_boat_outlined, size: 18),
            label: const Text('Ship Info'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: _busy ? null : _openExportSheet,
              icon: const Icon(Icons.ios_share, size: 16),
              label: const Text('Export'),
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          _tanks.isEmpty
              ? const Center(
                  child: Text(
                    'No spaces/tanks added yet.\nTap + Add Space / Tank below.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: _tanks.length,
                  itemBuilder: (ctx, i) {
                    final tank = _tanks[i];
                    final photos = _photosByTank[tank.id] ?? [];
                    return Card(
                      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tank.displayName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                      ),
                                      Text(
                                        '${photos.length} photos • Date: ${tank.inspectionDate}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    if (v == 'edit') {
                                      await _addOrEditTankDialog(existing: tank);
                                    } else if (v == 'delete') {
                                      await DatabaseService.instance.deleteTank(tank.id);
                                      await _load();
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'edit', child: Text('Edit Tank Header')),
                                    PopupMenuItem(value: 'delete', child: Text('Delete Tank')),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed: () => _captureForTank(tank),
                                    icon: const Icon(Icons.camera_alt, size: 18),
                                    label: const Text('+ Camera'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _batchImportGallery(tank),
                                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                                    label: const Text('Batch Gallery'),
                                  ),
                                ),
                              ],
                            ),
                            if (photos.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: photos.length,
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  mainAxisSpacing: 6,
                                  crossAxisSpacing: 6,
                                ),
                                itemBuilder: (ctx, pi) {
                                  final ph = photos[pi];
                                  final stageCol = Color(MarineTaxonomy.stageColorInt(ph.qualityStage));
                                  return GestureDetector(
                                    onTap: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AnnotationEditorScreen(
                                            report: _report,
                                            tank: tank,
                                            existingPhoto: ph,
                                          ),
                                        ),
                                      );
                                      await _load();
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(
                                        border: Border.all(color: stageCol, width: 3),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (File(ph.thumbImagePath).existsSync())
                                            Image.file(File(ph.thumbImagePath), fit: BoxFit.cover)
                                          else
                                            const Icon(Icons.broken_image),
                                          Positioned(
                                            top: 4,
                                            left: 4,
                                            child: Container(
                                              width: 14,
                                              height: 14,
                                              decoration: BoxDecoration(
                                                color: stageCol,
                                                shape: BoxShape.circle,
                                                border: Border.all(color: Colors.white, width: 1.5),
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            left: 0,
                                            right: 0,
                                            bottom: 0,
                                            child: Container(
                                              color: Colors.black54,
                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                              child: Text(
                                                'S${ph.qualityStage} • ${ph.structuralMember}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(color: Colors.white, fontSize: 10),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
          if (_busy)
            Container(
              color: Colors.black45,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(_busyMessage),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditTankDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Space / Tank'),
      ),
    );
  }
}
