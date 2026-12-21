import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../data/marine_taxonomy.dart';
import '../models/inspection_models.dart';
import 'database_service.dart';
import 'image_pipeline_service.dart';

class PdfExportService {
  static Future<File> generateReportPdf({
    required InspectionReport report,
    required ExportQualityProfile profile,
    required ReportGridMode gridMode,
  }) async {
    final company = await DatabaseService.instance.getCompanyProfile();
    final tanks = await DatabaseService.instance.getTanksForInspection(report.id);
    final tankPhotos = <String, List<PhotoEntry>>{};
    final renderedImages = <String, pw.MemoryImage>{};

    for (final tank in tanks) {
      final photos = await DatabaseService.instance.getPhotosForTank(tank.id);
      tankPhotos[tank.id] = photos;
      for (final photo in photos) {
        final jpgBytes = await ImagePipelineService.renderAnnotatedForExport(
          entry: photo,
          profile: profile,
          gridMode: gridMode,
        );
        renderedImages[photo.id] = pw.MemoryImage(jpgBytes);
      }
    }

    pw.MemoryImage? vesselCoverImg;
    if (report.vesselPhotoPath.isNotEmpty && File(report.vesselPhotoPath).existsSync()) {
      vesselCoverImg = pw.MemoryImage(await File(report.vesselPhotoPath).readAsBytes());
    }

    pw.MemoryImage? companyLogoImg;
    if (company.logoPath.isNotEmpty && File(company.logoPath).existsSync()) {
      companyLogoImg = pw.MemoryImage(await File(company.logoPath).readAsBytes());
    }

    final tocEntries = <Map<String, String>>[
      {'title': report.reportTitle.toUpperCase(), 'page': '3'},
      {'title': 'INTRODUCTION', 'page': '3'},
    ];
    int nextPage = 4;
    for (final tank in tanks) {
      final count = (tankPhotos[tank.id] ?? []).length;
      if (count == 0) continue;
      tocEntries.add({'title': tank.displayName, 'page': '$nextPage'});
      nextPage += (count / gridMode.perPage).ceil();
    }

    final doc = pw.Document(
      title: '${report.reportTitle} — ${report.vesselName}',
      author: report.inspectorName,
    );

    const crimson = PdfColor.fromInt(0xFFB91C1C);
    const navy = PdfColor.fromInt(0xFF1E4E8C);
    const headerTint = PdfColor.fromInt(0xFFC7D7F2);
    const charcoal = PdfColor.fromInt(0xFF333333);

    // ==================== PAGE 1: BRANDED COVER PAGE ====================
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 24),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Unified Vessel Cover Frame
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: crimson, width: 1.5),
                borderRadius: pw.BorderRadius.circular(14),
              ),
              child: pw.ClipRRect(
                horizontalRadius: 12,
                verticalRadius: 12,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      color: crimson,
                      padding: const pw.EdgeInsets.symmetric(vertical: 12),
                      child: pw.Text(
                        report.vesselName.toUpperCase(),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 22, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    if (vesselCoverImg != null)
                      pw.Image(vesselCoverImg, height: 270, fit: pw.BoxFit.cover)
                    else
                      pw.Container(
                        height: 210,
                        color: PdfColors.grey200,
                        alignment: pw.Alignment.center,
                        child: pw.Text(
                          '[ Vessel Cover Photo — Add in Ship Details ]',
                          style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 11),
                        ),
                      ),
                    pw.Container(
                      color: crimson,
                      padding: const pw.EdgeInsets.symmetric(vertical: 9),
                      child: pw.Text(
                        'IMO : ${report.imoNumber.isEmpty ? "N/A" : report.imoNumber}',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 14, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            pw.SizedBox(height: 36),
            pw.Text(
              report.reportTitle.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(color: charcoal, fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 22),
            if (report.clientName.isNotEmpty) _coverLine('Client: ${report.clientName}'),
            if (report.portLocation.isNotEmpty) _coverLine('Place: ${report.portLocation}'),
            if (report.inspectionDate.isNotEmpty) _coverLine('Date: ${report.inspectionDate}'),
            if (report.inspectorName.isNotEmpty) _coverLine('Technician: ${report.inspectorName}'),
            _coverLine('Vessel Type: ${report.shipType}   |   Class: ${report.classSociety.split(" - ").first}'),
            _coverLine('Survey: ${report.surveyType}${report.reportNumber.isNotEmpty ? "   |   Report No.: ${report.reportNumber}" : ""}'),
            pw.Spacer(),
            // Anchored Bottom Crimson Company Banner
            pw.Container(
              color: crimson,
              padding: const pw.EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (companyLogoImg != null) ...[
                    pw.Container(
                      width: 68,
                      height: 68,
                      color: PdfColors.white,
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Image(companyLogoImg, fit: pw.BoxFit.contain),
                    ),
                    pw.SizedBox(width: 14),
                  ],
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Text(
                          company.companyName,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          company.address,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Tel : ${company.phone}',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'E-mail: ${company.email}${company.website.isNotEmpty ? "   |   Website: ${company.website}" : ""}',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // ==================== PAGE 2: CONTENTS WITH DOT LEADERS ====================
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 40, 36, 36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Contents', style: pw.TextStyle(color: crimson, fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 16),
            ...tocEntries.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final rowColor = idx == 0 ? const PdfColor.fromInt(0xFFDC2626) : PdfColors.black;
              return pw.Padding(
                padding: const pw.EdgeInsets.only(left: 16, bottom: 8),
                child: pw.Row(
                  children: [
                    pw.Text(item['title']!, style: pw.TextStyle(fontSize: 11, color: rowColor)),
                    pw.SizedBox(width: 6),
                    pw.Expanded(
                      child: pw.Text(
                        '.' * 120,
                        maxLines: 1,
                        overflow: pw.TextOverflow.clip,
                        style: pw.TextStyle(fontSize: 10, color: rowColor),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    pw.Text(item['page']!, style: pw.TextStyle(fontSize: 11, color: rowColor)),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );

    // ==================== PAGE 3: INTRODUCTION & 4-STAGE GUIDE ====================
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 36),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                report.reportTitle.toUpperCase(),
                style: const pw.TextStyle(color: navy, fontSize: 18),
              ),
            ),
            pw.SizedBox(height: 20),
            pw.Text('INTRODUCTION', style: const pw.TextStyle(color: navy, fontSize: 13)),
            pw.SizedBox(height: 10),
            pw.Text(report.introLead, style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 3)),
            pw.SizedBox(height: 16),
            _stageBlock(1, report.stage1Def, navy),
            _stageBlock(2, report.stage2Def, navy),
            _stageBlock(3, report.stage3Def, navy),
            _stageBlock(4, report.stage4Def, navy),
          ],
        ),
      ),
    );

    // ==================== PAGE 4+: TIGHT 2-COLUMN PHOTO GRIDS ====================
    // A4 = 595.28 x 841.89 pt. With 31pt (~11mm) L/R margins, usable = 533pt (~188mm).
    final double gapPt = gridMode == ReportGridMode.grid2x2Square ? 18.0 : 11.0; // ~4mm tight gap!
    final double photoW = gridMode == ReportGridMode.grid2x3Square
        ? 207.0 // 73mm compact square
        : (533.0 - gapPt) / 2.0; // 261pt (~92mm) flush!
    final double photoH = photoW / gridMode.aspectRatio;

    for (final tank in tanks) {
      final photos = tankPhotos[tank.id] ?? [];
      if (photos.isEmpty) continue;

      for (int pageStart = 0; pageStart < photos.length; pageStart += gridMode.perPage) {
        final chunk = photos.sublist(
          pageStart,
          (pageStart + gridMode.perPage) > photos.length ? photos.length : (pageStart + gridMode.perPage),
        );

        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.fromLTRB(31, 28, 31, 22),
            build: (ctx) {
              final rows = <pw.Widget>[];
              for (int i = 0; i < chunk.length; i += 2) {
                final left = chunk[i];
                final right = (i + 1 < chunk.length) ? chunk[i + 1] : null;
                rows.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 8),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _photoCell(left, renderedImages[left.id]!, photoW, photoH, navy),
                        pw.SizedBox(width: gapPt),
                        if (right != null)
                          _photoCell(right, renderedImages[right.id]!, photoW, photoH, navy)
                        else
                          pw.SizedBox(width: photoW),
                      ],
                    ),
                  ),
                );
              }

              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  // Tank Header Bar flush with photo grid
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      color: headerTint,
                      border: pw.Border.all(color: navy, width: 1.0),
                    ),
                    child: pw.Row(
                      children: [
                        pw.Expanded(
                          flex: 4,
                          child: pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            child: pw.Text(
                              tank.displayName,
                              style: pw.TextStyle(color: navy, fontSize: 13, fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                        ),
                        pw.Container(
                          width: 115,
                          decoration: const pw.BoxDecoration(
                            border: pw.Border(left: pw.BorderSide(color: navy, width: 0.8)),
                          ),
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: pw.Text(
                            'Date: ${tank.inspectionDate}',
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(color: navy, fontSize: 10, fontStyle: pw.FontStyle.italic),
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  ...rows,
                ],
              );
            },
          ),
        );
      }
    }

    final dir = await getApplicationDocumentsDirectory();
    final safeVessel = report.vesselName.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final safeDate = report.inspectionDate.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
    final outFile = File(p.join(dir.path, 'PhotoReport_${safeVessel}_$safeDate.pdf'));
    await outFile.writeAsBytes(await doc.save(), flush: true);
    return outFile;
  }

  static pw.Widget _coverLine(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 9),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          style: const pw.TextStyle(color: PdfColor.fromInt(0xFF334155), fontSize: 11.5),
        ),
      );

  static pw.Widget _stageBlock(int stage, String def, PdfColor navy) {
    final label = MarineTaxonomy.stageLabels[stage] ?? '';
    final stageColor = PdfColor.fromInt(MarineTaxonomy.stageColorInt(stage));
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.RichText(
            text: pw.TextSpan(
              children: [
                pw.TextSpan(
                  text: 'Stage $stage: ',
                  style: pw.TextStyle(
                    color: navy,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    decoration: pw.TextDecoration.underline,
                  ),
                ),
                pw.TextSpan(
                  text: label,
                  style: pw.TextStyle(color: stageColor, fontSize: 11, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(def, style: const pw.TextStyle(fontSize: 10, lineSpacing: 2.5)),
        ],
      ),
    );
  }

  static pw.Widget _photoCell(PhotoEntry item, pw.MemoryImage img, double w, double h, PdfColor navy) {
    final label = MarineTaxonomy.stageLabels[item.qualityStage] ?? 'progressing';
    final stageColor = PdfColor.fromInt(MarineTaxonomy.stageColorInt(item.qualityStage));
    return pw.SizedBox(
      width: w,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.RichText(
            text: pw.TextSpan(
              children: [
                pw.TextSpan(
                  text: 'Stage ${item.qualityStage}: ',
                  style: pw.TextStyle(
                    color: navy,
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    decoration: pw.TextDecoration.underline,
                  ),
                ),
                pw.TextSpan(
                  text: label,
                  style: pw.TextStyle(color: stageColor, fontSize: 10.5, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Image(img, width: w, height: h, fit: pw.BoxFit.cover),
          pw.SizedBox(height: 3),
          pw.Text(
            item.remarks,
            style: const pw.TextStyle(fontSize: 9.2, color: PdfColor.fromInt(0xFF1E293B)),
            maxLines: 2,
            overflow: pw.TextOverflow.clip,
          ),
        ],
      ),
    );
  }
}
