import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/marine_taxonomy.dart';
import '../models/inspection_models.dart';
import '../services/database_service.dart';
import '../services/image_pipeline_service.dart';
import '../widgets/customizable_dropdown.dart';
import '../widgets/frame_autosuggest_field.dart';
import 'photo_capture_screen.dart';

class AnnotationEditorScreen extends StatefulWidget {
  final InspectionReport report;
  final TankSection tank;
  final PhotoEntry? existingPhoto;
  final String? newPhotoId;
  final String? newRawPath;
  final String? newThumbPath;
  final int sortOrder;

  const AnnotationEditorScreen({
    super.key,
    required this.report,
    required this.tank,
    this.existingPhoto,
    this.newPhotoId,
    this.newRawPath,
    this.newThumbPath,
    this.sortOrder = 1,
  });

  @override
  State<AnnotationEditorScreen> createState() => _AnnotationEditorScreenState();
}

class _AnnotationEditorScreenState extends State<AnnotationEditorScreen> {
  AnnotationToolType _activeTool = AnnotationToolType.arrow;
  int _activeColor = 0xFFDC2626;
  double _strokeRatio = 0.009;
  List<VectorAnnotation> _annotations = [];
  final List<VectorAnnotation> _redoStack = [];
  VectorAnnotation? _inProgress;

  late String _structuralMember;
  final _numberCtrl = TextEditingController();
  late String _optionalElement;
  late String _finding;
  final _remarksCtrl = TextEditingController();
  int _qualityStage = 2;
  bool _manualRemarksEdited = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existingPhoto;
    if (ex != null) {
      _annotations = List.from(ex.annotations);
      _structuralMember = ex.structuralMember;
      _numberCtrl.text = ex.memberNumber;
      _optionalElement = ex.optionalElement;
      _finding = ex.finding;
      _remarksCtrl.text = ex.remarks;
      _qualityStage = ex.qualityStage;
      _manualRemarksEdited = true;
    } else {
      _structuralMember = MarineTaxonomy.coreStructuralMembers.first;
      _optionalElement = '-';
      _finding = MarineTaxonomy.findings.first;
      _syncAutoRemarks();
    }
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  void _syncAutoRemarks({bool force = false}) {
    if (_manualRemarksEdited && !force) return;
    if (force) _manualRemarksEdited = false;
    _remarksCtrl.text = PhotoEntry.buildCaption(
      member: _structuralMember,
      number: _numberCtrl.text,
      optionalPart: _optionalElement,
      finding: _finding,
    );
  }

  String get _rawPath => widget.existingPhoto?.rawImagePath ?? widget.newRawPath!;
  String get _thumbPath => widget.existingPhoto?.thumbImagePath ?? widget.newThumbPath!;
  String get _photoId => widget.existingPhoto?.id ?? widget.newPhotoId!;

  PhotoEntry _buildEntry() => PhotoEntry(
        id: _photoId,
        tankId: widget.tank.id,
        sortOrder: widget.existingPhoto?.sortOrder ?? widget.sortOrder,
        rawImagePath: _rawPath,
        thumbImagePath: _thumbPath,
        structuralMember: _structuralMember,
        memberNumber: _numberCtrl.text.trim(),
        optionalElement: _optionalElement,
        finding: _finding,
        qualityStage: _qualityStage,
        remarks: _remarksCtrl.text.trim(),
        annotations: _annotations,
        capturedAt: widget.existingPhoto?.capturedAt ?? DateTime.now().toIso8601String(),
      );

  Future<void> _save({bool captureNext = false}) async {
    await DatabaseService.instance.upsertPhoto(_buildEntry());
    if (!mounted) return;
    if (captureNext) {
      final nextPhoto = await Navigator.push<ProcessedSquarePhoto>(
        context,
        MaterialPageRoute(
          builder: (_) => PhotoCaptureScreen(
            inspectionId: widget.report.id,
            tankTitle: widget.tank.displayName,
          ),
        ),
      );
      if (nextPhoto != null && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => AnnotationEditorScreen(
              report: widget.report,
              tank: widget.tank,
              newPhotoId: const Uuid().v4(),
              newRawPath: nextPhoto.rawPath,
              newThumbPath: nextPhoto.thumbPath,
              sortOrder: (widget.existingPhoto?.sortOrder ?? widget.sortOrder) + 1,
            ),
          ),
        );
        return;
      }
    }
    Navigator.pop(context, true);
  }

  Future<void> _deletePhoto() async {
    if (widget.existingPhoto == null) {
      Navigator.pop(context);
      return;
    }
    await DatabaseService.instance.deletePhoto(widget.existingPhoto!.id);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final stageColor = Color(MarineTaxonomy.stageColorInt(_qualityStage));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await DatabaseService.instance.upsertPhoto(_buildEntry());
        if (context.mounted) Navigator.pop(context, true);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back (Auto-saves photo)',
            onPressed: () => _save(captureNext: false),
          ),
          title: Text(widget.tank.displayName, overflow: TextOverflow.ellipsis),
          actions: [
            if (widget.existingPhoto != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Delete Photo',
                onPressed: _deletePhoto,
              ),
            TextButton.icon(
              onPressed: () => _save(captureNext: false),
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // Interactive 1:1 Annotation Canvas with live Stage-colored Border & Status Dot
            LayoutBuilder(
              builder: (ctx, constraints) {
                final side = math.min(constraints.maxWidth, 360.0);
                return Center(
                  child: Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      border: Border.all(color: stageColor, width: 5),
                    ),
                    child: GestureDetector(
                      onPanStart: (d) {
                        final pt = NormPoint(
                          (d.localPosition.dx / side).clamp(0.0, 1.0),
                          (d.localPosition.dy / side).clamp(0.0, 1.0),
                        );
                        setState(() {
                          _redoStack.clear();
                          _inProgress = VectorAnnotation(
                            id: const Uuid().v4(),
                            type: _activeTool,
                            points: [pt],
                            colorValue: _activeColor,
                            strokeRatio: _strokeRatio,
                          );
                        });
                      },
                      onPanUpdate: (d) {
                        if (_inProgress == null) return;
                        final pt = NormPoint(
                          (d.localPosition.dx / side).clamp(0.0, 1.0),
                          (d.localPosition.dy / side).clamp(0.0, 1.0),
                        );
                        setState(() {
                          final pts = List<NormPoint>.from(_inProgress!.points);
                          if (_activeTool == AnnotationToolType.marker) {
                            pts.add(pt);
                          } else {
                            if (pts.length == 1) {
                              pts.add(pt);
                            } else {
                              pts[1] = pt;
                            }
                          }
                          _inProgress = VectorAnnotation(
                            id: _inProgress!.id,
                            type: _inProgress!.type,
                            points: pts,
                            colorValue: _inProgress!.colorValue,
                            strokeRatio: _inProgress!.strokeRatio,
                          );
                        });
                      },
                      onPanEnd: (_) {
                        if (_inProgress != null) {
                          setState(() {
                            _annotations.add(_inProgress!);
                            _inProgress = null;
                          });
                        }
                      },
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (File(_rawPath).existsSync())
                            Image.file(File(_rawPath), fit: BoxFit.cover)
                          else
                            const Center(child: Icon(Icons.broken_image, size: 48)),
                          CustomPaint(
                            painter: _AnnotationCanvasPainter(
                              annotations: [
                                ..._annotations,
                                if (_inProgress != null) _inProgress!,
                              ],
                            ),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: stageColor,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            // Drawing Toolbar
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _toolBtn(AnnotationToolType.arrow, Icons.north_east, 'Arrow'),
                  _toolBtn(AnnotationToolType.circle, Icons.circle_outlined, 'Circle'),
                  _toolBtn(AnnotationToolType.square, Icons.crop_square, 'Square'),
                  _toolBtn(AnnotationToolType.marker, Icons.edit, 'Marker'),
                  const SizedBox(width: 8),
                  for (final col in [0xFFDC2626, 0xFFFACC15, 0xFF22C55E, 0xFF3B82F6, 0xFFFFFFFF])
                    GestureDetector(
                      onTap: () => setState(() => _activeColor = col),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Color(col),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _activeColor == col ? Colors.black : Colors.grey.shade400,
                            width: _activeColor == col ? 2.5 : 1,
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.undo, size: 20),
                    onPressed: _annotations.isEmpty
                        ? null
                        : () => setState(() => _redoStack.add(_annotations.removeLast())),
                  ),
                  IconButton(
                    icon: const Icon(Icons.redo, size: 20),
                    onPressed: _redoStack.isEmpty
                        ? null
                        : () => setState(() => _annotations.add(_redoStack.removeLast())),
                  ),
                  IconButton(
                    icon: const Icon(Icons.clear_all, size: 20),
                    onPressed: _annotations.isEmpty
                        ? null
                        : () => setState(() {
                              _annotations.clear();
                              _redoStack.clear();
                            }),
                  ),
                ],
              ),
            ),
            const Divider(height: 18),

            // 4-Stage Color-Coded Selector Pills
            const Text('Condition Stage (Sets Photo Border Color)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [1, 2, 3, 4].map((st) {
                final col = Color(MarineTaxonomy.stageColorInt(st));
                final lbl = MarineTaxonomy.stageLabels[st] ?? '';
                final selected = _qualityStage == st;
                return ChoiceChip(
                  selected: selected,
                  selectedColor: col,
                  backgroundColor: col.withValues(alpha: 0.12),
                  side: BorderSide(color: col, width: selected ? 2 : 1),
                  label: Text(
                    'Stage $st: $lbl',
                    style: TextStyle(
                      color: selected ? Colors.white : col,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  onSelected: (_) => setState(() => _qualityStage = st),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Quick-Tap Core 8 Structural Members (from photo app.xlsx)
            const Text('Quick Structural Member (Core 8)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: MarineTaxonomy.coreStructuralMembers.map((m) {
                final sel = _structuralMember == m;
                return ChoiceChip(
                  label: Text(m, style: const TextStyle(fontSize: 12)),
                  selected: sel,
                  onSelected: (_) => setState(() {
                    _structuralMember = m;
                    _syncAutoRemarks();
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            CustomizableDropdown(
              label: 'All Structural Members / Custom',
              fieldKey: 'structural_member',
              masterOptions: MarineTaxonomy.structuralMembers,
              value: _structuralMember,
              onChanged: (v) => setState(() {
                _structuralMember = v;
                _syncAutoRemarks();
              }),
            ),
            const SizedBox(height: 10),
            FrameAutoSuggestField(
              tankId: widget.tank.id,
              controller: _numberCtrl,
              label: 'Frame / Member No. (e.g. 45, FR 40-45)',
              onChanged: (_) => setState(_syncAutoRemarks),
            ),
            const SizedBox(height: 10),

            // 1-Tap Optional Element Chips
            const Text('Optional Sub-Part', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: MarineTaxonomy.optionalElements.map((opt) {
                final sel = _optionalElement == opt;
                return ChoiceChip(
                  label: Text(opt == '-' ? 'None' : opt, style: const TextStyle(fontSize: 12)),
                  selected: sel,
                  onSelected: (_) => setState(() {
                    _optionalElement = opt;
                    _syncAutoRemarks();
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            CustomizableDropdown(
              label: 'Defect / Finding',
              fieldKey: 'finding',
              masterOptions: MarineTaxonomy.findings,
              value: _finding,
              onChanged: (v) => setState(() {
                _finding = v;
                _syncAutoRemarks();
              }),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(
                  child: Text('Photo Caption / Remarks', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
                if (_manualRemarksEdited)
                  TextButton.icon(
                    onPressed: () => setState(() => _syncAutoRemarks(force: true)),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Reset Auto'),
                  ),
              ],
            ),
            TextField(
              controller: _remarksCtrl,
              maxLines: 2,
              onChanged: (_) => setState(() => _manualRemarksEdited = true),
              decoration: const InputDecoration(
                hintText: 'Auto-built from dropdowns above (or edit manually)',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _save(captureNext: false),
                    icon: const Icon(Icons.save),
                    label: const Text('Save & Back'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _save(captureNext: true),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Save & Next'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _toolBtn(AnnotationToolType type, IconData icon, String label) {
    final active = _activeTool == type;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: ChoiceChip(
        selected: active,
        avatar: Icon(icon, size: 16),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        onSelected: (_) => setState(() => _activeTool = type),
      ),
    );
  }
}

class _AnnotationCanvasPainter extends CustomPainter {
  final List<VectorAnnotation> annotations;
  const _AnnotationCanvasPainter({required this.annotations});

  @override
  void paint(Canvas canvas, Size size) {
    for (final ann in annotations) {
      if (ann.points.isEmpty) continue;
      final paint = Paint()
        ..color = Color(ann.colorValue)
        ..strokeWidth = math.max(2.0, ann.strokeRatio * size.width)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      Offset toPx(NormPoint p) => Offset(p.x * size.width, p.y * size.height);

      switch (ann.type) {
        case AnnotationToolType.marker:
          final path = Path()..moveTo(toPx(ann.points.first).dx, toPx(ann.points.first).dy);
          for (int i = 1; i < ann.points.length; i++) {
            final pt = toPx(ann.points[i]);
            path.lineTo(pt.dx, pt.dy);
          }
          canvas.drawPath(path, paint);
          break;
        case AnnotationToolType.circle:
          if (ann.points.length >= 2) {
            canvas.drawOval(Rect.fromPoints(toPx(ann.points.first), toPx(ann.points.last)), paint);
          }
          break;
        case AnnotationToolType.square:
          if (ann.points.length >= 2) {
            canvas.drawRect(Rect.fromPoints(toPx(ann.points.first), toPx(ann.points.last)), paint);
          }
          break;
        case AnnotationToolType.arrow:
          if (ann.points.length >= 2) {
            final start = toPx(ann.points.first);
            final end = toPx(ann.points.last);
            canvas.drawLine(start, end, paint);
            final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
            final headLen = math.max(12.0, size.width * 0.055);
            const spread = 0.45;
            canvas.drawLine(
              end,
              Offset(end.dx - headLen * math.cos(angle - spread), end.dy - headLen * math.sin(angle - spread)),
              paint,
            );
            canvas.drawLine(
              end,
              Offset(end.dx - headLen * math.cos(angle + spread), end.dy - headLen * math.sin(angle + spread)),
              paint,
            );
          }
          break;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnnotationCanvasPainter oldDelegate) => true;
}
