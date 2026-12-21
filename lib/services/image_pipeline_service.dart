import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../data/marine_taxonomy.dart';
import '../models/inspection_models.dart';

enum ExportQualityProfile {
  archive1440(1440, 88, 'Archive High-Res (1440px)'),
  classStandard1080(1080, 82, 'Class Standard (1080px — Recommended)'),
  quickShare800(800, 75, 'Quick Share / WhatsApp (800px)');

  final int sizePx;
  final int jpegQuality;
  final String label;
  const ExportQualityProfile(this.sizePx, this.jpegQuality, this.label);
}

enum ReportGridMode {
  grid2x3Wide(6, 1.42, '6 Photos / Page — Wide 4:3 (Exact Class Layout)'),
  grid2x2Square(4, 1.0, '4 Photos / Page — Large 1:1 Square'),
  grid2x3Square(6, 1.0, '6 Photos / Page — Compact 1:1 Square');

  final int perPage;
  final double aspectRatio; // width / height
  final String label;
  const ReportGridMode(this.perPage, this.aspectRatio, this.label);
}

class ProcessedSquarePhoto {
  final String rawPath;
  final String thumbPath;
  const ProcessedSquarePhoto({required this.rawPath, required this.thumbPath});
}

Map<String, Uint8List> _cropSquareInIsolate(Uint8List sourceBytes) {
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) throw Exception('Unable to decode captured image.');
  final oriented = img.bakeOrientation(decoded);
  final side = math.min(oriented.width, oriented.height);
  final offsetX = ((oriented.width - side) / 2).round();
  final offsetY = ((oriented.height - side) / 2).round();
  final square = img.copyCrop(oriented, x: offsetX, y: offsetY, width: side, height: side);

  final master = side > 1440
      ? img.copyResize(square, width: 1440, height: 1440, interpolation: img.Interpolation.cubic)
      : square;
  final thumb = img.copyResize(square, width: 300, height: 300, interpolation: img.Interpolation.linear);

  return {
    'master': Uint8List.fromList(img.encodeJpg(master, quality: 90)),
    'thumb': Uint8List.fromList(img.encodeJpg(thumb, quality: 78)),
  };
}

Uint8List _normalizeCoverInIsolate(Uint8List sourceBytes) {
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) return sourceBytes;
  final oriented = img.bakeOrientation(decoded);
  final resized = oriented.width > 1600
      ? img.copyResize(oriented, width: 1600, interpolation: img.Interpolation.cubic)
      : oriented;
  return Uint8List.fromList(img.encodeJpg(resized, quality: 88));
}

Uint8List _encodeExportJpeg(Map<String, dynamic> args) {
  final decoded = img.decodePng(args['png'] as Uint8List)!;
  return Uint8List.fromList(img.encodeJpg(decoded, quality: args['quality'] as int));
}

class ImagePipelineService {
  static Future<void> _atomicWrite(String targetPath, Uint8List bytes) async {
    final tmpFile = File('$targetPath.tmp');
    await tmpFile.writeAsBytes(bytes, flush: true);
    await tmpFile.rename(targetPath);
  }

  /// Stores a permanent normalized copy of vessel cover photo or company logo inside app docs.
  static Future<String> persistAssetImage(File source, String namePrefix) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, 'assets'));
    if (!await folder.exists()) await folder.create(recursive: true);
    final outPath = p.join(folder.path, '${namePrefix}_${DateTime.now().millisecondsSinceEpoch}.jpg');
    final rawBytes = await source.readAsBytes();
    final normalized = await compute(_normalizeCoverInIsolate, rawBytes);
    await _atomicWrite(outPath, normalized);
    return outPath;
  }

  /// Center-crops any camera/gallery image into a strict 1:1 square master + 300px thumbnail.
  static Future<ProcessedSquarePhoto> ingestSquarePhoto({
    required File sourceFile,
    required String inspectionId,
    required String photoId,
  }) async {
    final bytes = await sourceFile.readAsBytes();
    final result = await compute(_cropSquareInIsolate, bytes);

    final docsDir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docsDir.path, 'inspections', inspectionId));
    if (!await folder.exists()) await folder.create(recursive: true);

    final rawPath = p.join(folder.path, '${photoId}_raw.jpg');
    final thumbPath = p.join(folder.path, '${photoId}_thumb.jpg');

    await _atomicWrite(rawPath, result['master']!);
    await _atomicWrite(thumbPath, result['thumb']!);

    return ProcessedSquarePhoto(rawPath: rawPath, thumbPath: thumbPath);
  }

  /// Flattens vector annotations + Stage color-coded frame & top-left status dot
  /// at the chosen export resolution & aspect ratio (4:3 Wide or 1:1 Square).
  static Future<Uint8List> renderAnnotatedForExport({
    required PhotoEntry entry,
    required ExportQualityProfile profile,
    ReportGridMode gridMode = ReportGridMode.grid2x3Wide,
  }) async {
    final rawBytes = await File(entry.rawImagePath).readAsBytes();
    final int outW = profile.sizePx;
    final int outH = (profile.sizePx / gridMode.aspectRatio).round();

    final codec = await ui.instantiateImageCodec(
      rawBytes,
      targetWidth: outW,
      targetHeight: outW,
    );
    final frame = await codec.getNextFrame();
    final ui.Image baseImage = frame.image;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final double w = outW.toDouble();
    final double h = outH.toDouble();

    // Center-crop vertically if exporting 4:3 Wide from 1:1 square master
    final double srcH = baseImage.width / gridMode.aspectRatio;
    final double srcTop = (baseImage.height - srcH) / 2.0;
    final Rect srcRect = Rect.fromLTWH(0, srcTop, baseImage.width.toDouble(), srcH);
    final Rect dstRect = Rect.fromLTWH(0, 0, w, h);

    canvas.drawImageRect(baseImage, srcRect, dstRect, Paint()..filterQuality = FilterQuality.high);

    // Draw vector annotations mapped cleanly into visible region
    for (final ann in entry.annotations) {
      _drawAnnotationOnCanvas(canvas, ann, w, h, srcTop / baseImage.height, srcH / baseImage.height);
    }

    // Thick Stage-colored outer boundary matching PHOTO REPORT (1).docx
    final stageColor = Color(MarineTaxonomy.stageColorInt(entry.qualityStage));
    final borderWidth = math.max(8.0, w * 0.015);
    canvas.drawRect(
      Rect.fromLTWH(borderWidth / 2, borderWidth / 2, w - borderWidth, h - borderWidth),
      Paint()
        ..color = stageColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth,
    );

    // Top-left circular stage indicator dot with crisp white ring
    final dotRadius = w * 0.036;
    final dotCenter = Offset(borderWidth + dotRadius + w * 0.016, borderWidth + dotRadius + w * 0.016);
    canvas.drawCircle(dotCenter, dotRadius + 3.5, Paint()..color = Colors.white);
    canvas.drawCircle(dotCenter, dotRadius, Paint()..color = stageColor);

    final picture = recorder.endRecording();
    final rendered = await picture.toImage(outW, outH);
    final byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
    baseImage.dispose();
    rendered.dispose();

    return compute(_encodeExportJpeg, {
      'png': byteData!.buffer.asUint8List(),
      'quality': profile.jpegQuality,
    });
  }

  static void _drawAnnotationOnCanvas(
    Canvas canvas,
    VectorAnnotation ann,
    double outW,
    double outH,
    double normTop,
    double normSpan,
  ) {
    if (ann.points.isEmpty) return;
    final paint = Paint()
      ..color = Color(ann.colorValue)
      ..strokeWidth = math.max(2.5, ann.strokeRatio * outW)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    Offset toPx(NormPoint pt) => Offset(
          pt.x * outW,
          ((pt.y - normTop) / normSpan) * outH,
        );

    switch (ann.type) {
      case AnnotationToolType.marker:
        final path = Path();
        final first = toPx(ann.points.first);
        path.moveTo(first.dx, first.dy);
        for (int i = 1; i < ann.points.length; i++) {
          final p = toPx(ann.points[i]);
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, paint);
        break;
      case AnnotationToolType.circle:
        if (ann.points.length < 2) return;
        canvas.drawOval(Rect.fromPoints(toPx(ann.points.first), toPx(ann.points.last)), paint);
        break;
      case AnnotationToolType.square:
        if (ann.points.length < 2) return;
        canvas.drawRect(Rect.fromPoints(toPx(ann.points.first), toPx(ann.points.last)), paint);
        break;
      case AnnotationToolType.arrow:
        if (ann.points.length < 2) return;
        final start = toPx(ann.points.first);
        final end = toPx(ann.points.last);
        canvas.drawLine(start, end, paint);
        final angle = math.atan2(end.dy - start.dy, end.dx - start.dx);
        final headLen = math.max(18.0, outW * 0.045);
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
        break;
    }
  }
}
