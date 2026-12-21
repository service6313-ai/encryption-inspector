import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../models/inspection_models.dart';
import '../services/image_pipeline_service.dart';
import 'annotation_editor_screen.dart';

/// Locked 1:1 Square Camera Viewfinder with Dark-Tank Torch Toggle & Gallery 1:1 Import.
class PhotoCaptureScreen extends StatefulWidget {
  final InspectionReport report;
  final TankSection tank;
  final int nextSortOrder;

  const PhotoCaptureScreen({
    super.key,
    required this.report,
    required this.tank,
    required this.nextSortOrder,
  });

  @override
  State<PhotoCaptureScreen> createState() => _PhotoCaptureScreenState();
}

class _PhotoCaptureScreenState extends State<PhotoCaptureScreen> {
  CameraController? _controller;
  bool _torchOn = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cams = await availableCameras();
    if (cams.isEmpty) return;
    final ctrl = CameraController(cams.first, ResolutionPreset.high, enableAudio: false);
    await ctrl.initialize();
    if (mounted) setState(() => _controller = ctrl);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _processAndOpenEditor(File rawFile) async {
    setState(() => _busy = true);
    try {
      final photoId = const Uuid().v4();
      final processed = await ImagePipelineService.ingestSquarePhoto(
        sourceFile: rawFile,
        inspectionId: widget.report.id,
        photoId: photoId,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AnnotationEditorScreen(
            report: widget.report,
            tank: widget.tank,
            newPhotoId: photoId,
            newRawPath: processed.rawPath,
            newThumbPath: processed.thumbPath,
            sortOrder: widget.nextSortOrder,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Tanks',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('${widget.tank.displayName} — 1:1'),
        actions: [
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
            tooltip: 'Tank Torch',
            onPressed: () async {
              if (_controller == null) return;
              _torchOn = !_torchOn;
              await _controller!.setFlashMode(_torchOn ? FlashMode.torch : FlashMode.off);
              setState(() {});
            },
          ),
        ],
      ),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_controller != null && _controller!.value.isInitialized)
            Center(
              child: AspectRatio(
                aspectRatio: 1.0,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _controller!.value.previewSize!.height,
                        height: _controller!.value.previewSize!.width,
                        child: CameraPreview(_controller!),
                      ),
                    ),
                  ),
                ),
              ),
            )
          else
            const AspectRatio(
              aspectRatio: 1.0,
              child: Center(child: CircularProgressIndicator(color: Colors.white)),
            ),
          const SizedBox(height: 24),
          if (_busy)
            const CircularProgressIndicator(color: Colors.white)
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: const Icon(Icons.photo_library, color: Colors.white, size: 32),
                  tooltip: 'Import from Gallery (Auto 1:1 Crop)',
                  onPressed: () async {
                    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
                    if (picked != null) await _processAndOpenEditor(File(picked.path));
                  },
                ),
                GestureDetector(
                  onTap: () async {
                    if (_controller == null) return;
                    final shot = await _controller!.takePicture();
                    await _processAndOpenEditor(File(shot.path));
                  },
                  child: Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                      color: Colors.white24,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
        ],
      ),
    );
  }
}
