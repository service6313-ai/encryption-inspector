import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../data/marine_taxonomy.dart';
import '../models/inspection_models.dart';
import 'database_service.dart';
import 'image_pipeline_service.dart';

/// 100% Offline On-Device Microsoft Word (.docx) OpenXML Generator.
/// Exact layout match to PHOTO REPORT (1).docx:
/// - Page 1: Full-page Cover (Red Vessel Banner + Wide Ship Photo + Red IMO Banner + Centered Title/Particulars + Bottom Crimson Footer with Company Logo)
/// - Page 2: Contents with right-aligned dot leaders
/// - Page 3: Introduction with 4-Stage color-coded definitions
/// - Page 4+: Tight 2-column photo grid (92mm x 65mm with 4mm gap = 188mm flush with Tank Header)
class DocxExportService {
  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static Future<File> generateReportDocx({
    required InspectionReport report,
    required ExportQualityProfile profile,
    required ReportGridMode gridMode,
  }) async {
    final company = await DatabaseService.instance.getCompanyProfile();
    final tanks = await DatabaseService.instance.getTanksForInspection(report.id);
    final archive = Archive();

    final mediaRels = StringBuffer();
    final bodyXml = StringBuffer();
    int relId = 10;
    int docPrId = 1;

    // Exact EMU dimensions (1 mm = 36,000 EMU; 1 mm = 56.69 twips)
    // Usable A4 width with 11mm L/R margins = 188 mm = 10,658 twips
    const int pageUsableTwips = 10658;
    int photoW;
    int photoH;
    int colTwips;
    int gapTwips;
    if (gridMode == ReportGridMode.grid2x3Wide) {
      photoW = 3312000; // 92.0 mm
      photoH = 2340000; // 65.0 mm (matches PHOTO REPORT (1).docx 91.5x64mm)
      colTwips = 5216;  // 92.0 mm
      gapTwips = 226;   // 4.0 mm tight gap (5216+226+5216 = 10658)
    } else if (gridMode == ReportGridMode.grid2x2Square) {
      photoW = 3240000; // 90.0 mm
      photoH = 3240000; // 90.0 mm
      colTwips = 5102;  // 90.0 mm
      gapTwips = 454;   // 8.0 mm gap (5102+454+5102 = 10658)
    } else {
      photoW = 2628000; // 73.0 mm compact square (fits 6/page)
      photoH = 2628000; // 73.0 mm
      colTwips = 4138;  // 73.0 mm
      gapTwips = 226;   // 4.0 mm tight gap
    }

    // ==================== PAGE 1: BRANDED COVER PAGE ====================
    // Unified Vessel Card Table: Red Header + Full-Width Vessel Photo + Red IMO Footer
    final coverCardRows = StringBuffer();
    coverCardRows.write('<w:tr><w:tc><w:tcPr><w:tcW w:w="$pageUsableTwips" w:type="dxa"/>'
        '<w:shd w:val="clear" w:fill="B91C1C"/>'
        '<w:tcMar><w:top w:w="140" w:type="dxa"/><w:bottom w:w="140" w:type="dxa"/></w:tcMar></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="0"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="44"/></w:rPr>'
        '<w:t>${_esc(report.vesselName.toUpperCase())}</w:t></w:r></w:p></w:tc></w:tr>');

    bool hasCoverPhoto = report.vesselPhotoPath.isNotEmpty && File(report.vesselPhotoPath).existsSync();
    if (hasCoverPhoto) {
      final coverRId = 'rId${relId++}';
      final bytes = await File(report.vesselPhotoPath).readAsBytes();
      archive.addFile(ArchiveFile('word/media/cover.jpg', bytes.length, bytes));
      mediaRels.write(
          '<Relationship Id="$coverRId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/cover.jpg"/>');
      coverCardRows.write('<w:tr><w:tc><w:tcPr><w:tcW w:w="$pageUsableTwips" w:type="dxa"/>'
          '<w:tcMar><w:top w:w="0" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/><w:left w:w="0" w:type="dxa"/><w:right w:w="0" w:type="dxa"/></w:tcMar></w:tcPr>'
          '${_inlineImageParagraph(coverRId, docPrId++, 6768000, 3600000, center: true)}'
          '</w:tc></w:tr>');
    } else {
      coverCardRows.write('<w:tr><w:tc><w:tcPr><w:tcW w:w="$pageUsableTwips" w:type="dxa"/>'
          '<w:shd w:val="clear" w:fill="F1F5F9"/>'
          '<w:tcMar><w:top w:w="1400" w:type="dxa"/><w:bottom w:w="1400" w:type="dxa"/></w:tcMar></w:tcPr>'
          '<w:p><w:pPr><w:jc w:val="center"/></w:pPr>'
          '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="64748B"/><w:sz w:val="22"/></w:rPr>'
          '<w:t>[ Vessel Cover Photo — Add in Ship Details ]</w:t></w:r></w:p></w:tc></w:tr>');
    }

    coverCardRows.write('<w:tr><w:tc><w:tcPr><w:tcW w:w="$pageUsableTwips" w:type="dxa"/>'
        '<w:shd w:val="clear" w:fill="B91C1C"/>'
        '<w:tcMar><w:top w:w="120" w:type="dxa"/><w:bottom w:w="120" w:type="dxa"/></w:tcMar></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="0"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="28"/></w:rPr>'
        '<w:t>IMO : ${_esc(report.imoNumber.isEmpty ? "N/A" : report.imoNumber)}</w:t></w:r></w:p></w:tc></w:tr>');

    bodyXml.write('<w:tbl><w:tblPr><w:tblW w:w="$pageUsableTwips" w:type="dxa"/><w:jc w:val="center"/>'
        '<w:tblBorders>'
        '<w:top w:val="single" w:sz="8" w:color="991B1B"/><w:bottom w:val="single" w:sz="8" w:color="991B1B"/>'
        '<w:left w:val="single" w:sz="8" w:color="991B1B"/><w:right w:val="single" w:sz="8" w:color="991B1B"/>'
        '<w:insideH w:val="none"/><w:insideV w:val="none"/>'
        '</w:tblBorders></w:tblPr>'
        '<w:tblGrid><w:gridCol w:w="$pageUsableTwips"/></w:tblGrid>'
        '$coverCardRows</w:tbl>');

    // Centered Report Title (matching PHOTO REPORT (1).docx)
    bodyXml.write('<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="520" w:after="300"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="333333"/><w:sz w:val="42"/></w:rPr>'
        '<w:t>${_esc(report.reportTitle.toUpperCase())}</w:t></w:r></w:p>');

    // Clean Centered Particulars Block (exact PHOTO REPORT (1).docx feel)
    final coverLines = <String>[
      if (report.clientName.isNotEmpty) 'Client: ${report.clientName}',
      if (report.portLocation.isNotEmpty) 'Place: ${report.portLocation}',
      if (report.inspectionDate.isNotEmpty) 'Date: ${report.inspectionDate}',
      if (report.inspectorName.isNotEmpty) 'Technician: ${report.inspectorName}',
      'Vessel Type: ${report.shipType}   |   Class: ${report.classSociety.split(" - ").first}',
      'Survey: ${report.surveyType}${report.reportNumber.isNotEmpty ? "   |   Report No.: ${report.reportNumber}" : ""}',
    ];
    for (final line in coverLines) {
      bodyXml.write('<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="60" w:after="80"/></w:pPr>'
          '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="334155"/><w:sz w:val="23"/></w:rPr>'
          '<w:t>${_esc(line)}</w:t></w:r></w:p>');
    }

    // Spacer to anchor Company Footer cleanly at bottom of Page 1
    bodyXml.write('<w:p><w:pPr><w:spacing w:before="900" w:after="0"/></w:pPr></w:p>');

    // Bottom Crimson Company Branding Banner (with Logo on Left if uploaded)
    final bool hasLogo = company.logoPath.isNotEmpty && File(company.logoPath).existsSync();
    String logoCellXml = '';
    int textColTwips = pageUsableTwips;
    if (hasLogo) {
      final logoRId = 'rId${relId++}';
      final logoBytes = await File(company.logoPath).readAsBytes();
      archive.addFile(ArchiveFile('word/media/company_logo.jpg', logoBytes.length, logoBytes));
      mediaRels.write(
          '<Relationship Id="$logoRId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/company_logo.jpg"/>');
      logoCellXml = '<w:tc><w:tcPr><w:tcW w:w="2200" w:type="dxa"/><w:vAlign w:val="center"/>'
          '<w:shd w:val="clear" w:fill="B91C1C"/>'
          '<w:tcMar><w:top w:w="140" w:bottom="140" w:left="160" w:right="80" w:type="dxa"/></w:tcMar></w:tcPr>'
          '${_inlineImageParagraph(logoRId, docPrId++, 1260000, 1260000, center: true)}'
          '</w:tc>';
      textColTwips = pageUsableTwips - 2200;
    }

    final footerInfoCell = '<w:tc><w:tcPr><w:tcW w:w="$textColTwips" w:type="dxa"/><w:vAlign w:val="center"/>'
        '<w:shd w:val="clear" w:fill="B91C1C"/>'
        '<w:tcMar><w:top w:w="160" w:type="dxa"/><w:bottom w:w="160" w:type="dxa"/><w:left w:w="160" w:type="dxa"/><w:right w:w="160" w:type="dxa"/></w:tcMar></w:tcPr>'
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="60"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="32"/></w:rPr>'
        '<w:t>${_esc(company.companyName)}</w:t></w:r></w:p>'
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="30"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="20"/></w:rPr>'
        '<w:t>${_esc(company.address)}</w:t></w:r></w:p>'
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="30"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="20"/></w:rPr>'
        '<w:t>Tel : ${_esc(company.phone)}</w:t></w:r></w:p>'
        '<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="0" w:after="30"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="FFFFFF"/><w:sz w:val="20"/></w:rPr>'
        '<w:t>E-mail: ${_esc(company.email)}${company.website.isNotEmpty ? "   |   Website: ${_esc(company.website)}" : ""}</w:t></w:r></w:p>'
        '</w:tc>';

    bodyXml.write('<w:tbl><w:tblPr><w:tblW w:w="$pageUsableTwips" w:type="dxa"/><w:jc w:val="center"/>'
        '<w:tblBorders><w:top w:val="none"/><w:bottom w:val="none"/><w:left w:val="none"/><w:right w:val="none"/><w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
        '<w:tblGrid>${hasLogo ? '<w:gridCol w:w="2200"/>' : ''}<w:gridCol w:w="$textColTwips"/></w:tblGrid>'
        '<w:tr><w:trPr><w:cantSplit/></w:trPr>$logoCellXml$footerInfoCell</w:tr></w:tbl>');

    // ==================== PAGE 2: TABLE OF CONTENTS ====================
    bodyXml.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
    bodyXml.write('<w:p><w:pPr><w:spacing w:before="60" w:after="180"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="B91C1C"/><w:sz w:val="34"/></w:rPr>'
        '<w:t>Contents</w:t></w:r></w:p>');

    final tocRows = <List<String>>[
      [report.reportTitle.toUpperCase(), '3'],
      ['INTRODUCTION', '3'],
    ];
    final tankPhotoCache = <String, List<PhotoEntry>>{};
    int nextPage = 4;
    for (final tank in tanks) {
      final photos = await DatabaseService.instance.getPhotosForTank(tank.id);
      tankPhotoCache[tank.id] = photos;
      if (photos.isEmpty) continue;
      tocRows.add([tank.displayName, '$nextPage']);
      nextPage += (photos.length / gridMode.perPage).ceil();
    }

    for (int idx = 0; idx < tocRows.length; idx++) {
      final r = tocRows[idx];
      final color = idx == 0 ? 'DC2626' : '1E293B';
      bodyXml.write('<w:p><w:pPr><w:ind w:left="360"/><w:spacing w:before="40" w:after="80"/>'
          '<w:tabs><w:tab w:val="right" w:leader="dot" w:pos="$pageUsableTwips"/></w:tabs></w:pPr>'
          '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="$color"/><w:sz w:val="22"/></w:rPr>'
          '<w:t>${_esc(r[0])}</w:t></w:r>'
          '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="$color"/><w:sz w:val="22"/></w:rPr>'
          '<w:tab/><w:t>${_esc(r[1])}</w:t></w:r></w:p>');
    }

    // ==================== PAGE 3: INTRODUCTION & 4-STAGE GUIDE ====================
    bodyXml.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');
    bodyXml.write('<w:p><w:pPr><w:jc w:val="center"/><w:spacing w:before="80" w:after="260"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="1E4E8C"/><w:sz w:val="36"/></w:rPr>'
        '<w:t>${_esc(report.reportTitle.toUpperCase())}</w:t></w:r></w:p>');
    bodyXml.write('<w:p><w:pPr><w:spacing w:before="60" w:after="140"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="1E4E8C"/><w:sz w:val="26"/></w:rPr>'
        '<w:t>INTRODUCTION</w:t></w:r></w:p>');

    for (final para in report.introLead.split('\n\n')) {
      bodyXml.write('<w:p><w:pPr><w:spacing w:before="0" w:after="140"/></w:pPr>'
          '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="1E293B"/><w:sz w:val="21"/></w:rPr>'
          '<w:t>${_esc(para.trim())}</w:t></w:r></w:p>');
    }
    bodyXml.write(_stagePara(1, report.stage1Def));
    bodyXml.write(_stagePara(2, report.stage2Def));
    bodyXml.write(_stagePara(3, report.stage3Def));
    bodyXml.write(_stagePara(4, report.stage4Def));

    // ==================== PAGE 4+: TANK PHOTO GRIDS ====================
    for (final tank in tanks) {
      final photos = tankPhotoCache[tank.id] ?? [];
      if (photos.isEmpty) continue;

      for (int pageStart = 0; pageStart < photos.length; pageStart += gridMode.perPage) {
        final chunk = photos.sublist(
          pageStart,
          (pageStart + gridMode.perPage) > photos.length ? photos.length : (pageStart + gridMode.perPage),
        );

        bodyXml.write('<w:p><w:r><w:br w:type="page"/></w:r></w:p>');

        // Tank Header Banner (exact 188mm flush width: 148mm title + 40mm date)
        bodyXml.write('<w:tbl><w:tblPr><w:tblW w:w="$pageUsableTwips" w:type="dxa"/><w:jc w:val="center"/>'
            '<w:tblBorders>'
            '<w:top w:val="single" w:sz="8" w:color="1E3A8A"/><w:bottom w:val="single" w:sz="8" w:color="1E3A8A"/>'
            '<w:left w:val="single" w:sz="8" w:color="1E3A8A"/><w:right w:val="single" w:sz="8" w:color="1E3A8A"/>'
            '<w:insideV w:val="single" w:sz="6" w:color="1E3A8A"/>'
            '</w:tblBorders></w:tblPr>'
            '<w:tblGrid><w:gridCol w:w="8390"/><w:gridCol w:w="2268"/></w:tblGrid>'
            '<w:tr><w:trPr><w:cantSplit/></w:trPr>'
            '<w:tc><w:tcPr><w:tcW w:w="8390" w:type="dxa"/><w:shd w:val="clear" w:fill="C7D7F2"/>'
            '<w:tcMar><w:top w:w="80" w:type="dxa"/><w:bottom w:w="80" w:type="dxa"/><w:left w:w="120" w:type="dxa"/><w:right w:w="80" w:type="dxa"/></w:tcMar></w:tcPr>'
            '<w:p><w:pPr><w:spacing w:before="0" w:after="0"/></w:pPr>'
            '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="1E3A8A"/><w:sz w:val="26"/></w:rPr>'
            '<w:t>${_esc(tank.displayName)}</w:t></w:r></w:p></w:tc>'
            '<w:tc><w:tcPr><w:tcW w:w="2268" w:type="dxa"/><w:shd w:val="clear" w:fill="C7D7F2"/><w:vAlign w:val="center"/>'
            '<w:tcMar><w:top w:w="80" w:type="dxa"/><w:bottom w:w="80" w:type="dxa"/><w:left w:w="80" w:type="dxa"/><w:right w:w="100" w:type="dxa"/></w:tcMar></w:tcPr>'
            '<w:p><w:pPr><w:jc w:val="right"/><w:spacing w:before="0" w:after="0"/></w:pPr>'
            '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:i/><w:color w:val="1E3A8A"/><w:sz w:val="21"/></w:rPr>'
            '<w:t>Date: ${_esc(tank.inspectionDate)}</w:t></w:r></w:p></w:tc>'
            '</w:tr></w:tbl>');

        // Tiny spacer below tank header
        bodyXml.write('<w:p><w:pPr><w:spacing w:before="0" w:after="60"/></w:pPr></w:p>');

        // Tight 3-column table: [Photo Col] [4mm Gap Col] [Photo Col]
        final int gridTotalTwips = colTwips * 2 + gapTwips;
        bodyXml.write('<w:tbl><w:tblPr><w:tblW w:w="$gridTotalTwips" w:type="dxa"/><w:jc w:val="center"/>'
            '<w:tblLayout w:type="fixed"/>'
            '<w:tblBorders><w:top w:val="none"/><w:bottom w:val="none"/><w:left w:val="none"/><w:right w:val="none"/><w:insideH w:val="none"/><w:insideV w:val="none"/></w:tblBorders></w:tblPr>'
            '<w:tblGrid><w:gridCol w:w="$colTwips"/><w:gridCol w:w="$gapTwips"/><w:gridCol w:w="$colTwips"/></w:tblGrid>');

        for (int i = 0; i < chunk.length; i += 2) {
          final left = chunk[i];
          final right = (i + 1 < chunk.length) ? chunk[i + 1] : null;
          bodyXml.write('<w:tr><w:trPr><w:cantSplit/></w:trPr>');

          for (final item in [left, right]) {
            if (item == right) {
              // Tight center spacer column (4mm)
              bodyXml.write('<w:tc><w:tcPr><w:tcW w:w="$gapTwips" w:type="dxa"/></w:tcPr><w:p/></w:tc>');
            }
            if (item == null) {
              bodyXml.write('<w:tc><w:tcPr><w:tcW w:w="$colTwips" w:type="dxa"/></w:tcPr><w:p/></w:tc>');
              continue;
            }
            final imgBytes = await ImagePipelineService.renderAnnotatedForExport(
              entry: item,
              profile: profile,
              gridMode: gridMode,
            );
            final rId = 'rId${relId++}';
            final mediaName = 'img_${item.id}.jpg';
            archive.addFile(ArchiveFile('word/media/$mediaName', imgBytes.length, imgBytes));
            mediaRels.write(
                '<Relationship Id="$rId" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/$mediaName"/>');

            final stageLabel = MarineTaxonomy.stageLabels[item.qualityStage] ?? 'progressing';
            final stageHex = MarineTaxonomy.stageColorHex(item.qualityStage);

            bodyXml.write('<w:tc><w:tcPr><w:tcW w:w="$colTwips" w:type="dxa"/>'
                '<w:tcMar><w:top w:w="30" w:type="dxa"/><w:bottom w:w="90" w:type="dxa"/><w:left w:w="0" w:type="dxa"/><w:right w:w="0" w:type="dxa"/></w:tcMar></w:tcPr>'
                '<w:p><w:pPr><w:spacing w:before="0" w:after="40"/></w:pPr>'
                '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:u w:val="single"/><w:color w:val="1E4E8C"/><w:sz w:val="21"/></w:rPr>'
                '<w:t xml:space="preserve">Stage ${item.qualityStage}: </w:t></w:r>'
                '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="$stageHex"/><w:sz w:val="21"/></w:rPr>'
                '<w:t>${_esc(stageLabel)}</w:t></w:r></w:p>'
                '${_inlineImageParagraph(rId, docPrId++, photoW, photoH, center: false)}'
                '<w:p><w:pPr><w:spacing w:before="40" w:after="40"/></w:pPr>'
                '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="1E293B"/><w:sz w:val="19"/></w:rPr>'
                '<w:t>${_esc(item.remarks)}</w:t></w:r></w:p>'
                '</w:tc>');
          }
          bodyXml.write('</w:tr>');
        }
        bodyXml.write('</w:tbl>');
      }
    }

    // Standard OOXML Parts with tight 11mm L/R margins matching A4 usable 188mm
    final documentXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
  xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"
  xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
  xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
  <w:body>
    $bodyXml
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="680" w:right="624" w:bottom="540" w:left="624"/>
    </w:sectPr>
  </w:body>
</w:document>''';

    const contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="jpg" ContentType="image/jpeg"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';

    const rootRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';

    final docRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  $mediaRels
</Relationships>''';

    void addXml(String path, String xml) {
      final b = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, b.length, b));
    }

    addXml('[Content_Types].xml', contentTypesXml);
    addXml('_rels/.rels', rootRelsXml);
    addXml('word/document.xml', documentXml);
    addXml('word/_rels/document.xml.rels', docRelsXml);

    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive)!);
    final dir = await getApplicationDocumentsDirectory();
    final safeVessel = report.vesselName.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final safeDate = report.inspectionDate.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '-');
    final outFile = File(p.join(dir.path, 'PhotoReport_${safeVessel}_$safeDate.docx'));
    await outFile.writeAsBytes(zipBytes, flush: true);
    return outFile;
  }

  static String _stagePara(int stage, String desc) {
    final label = MarineTaxonomy.stageLabels[stage] ?? '';
    final hex = MarineTaxonomy.stageColorHex(stage);
    return '<w:p><w:pPr><w:spacing w:before="140" w:after="50"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:u w:val="single"/><w:color w:val="1E4E8C"/><w:sz w:val="22"/></w:rPr>'
        '<w:t xml:space="preserve">Stage $stage: </w:t></w:r>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:color w:val="$hex"/><w:sz w:val="22"/></w:rPr>'
        '<w:t>${_esc(label)}</w:t></w:r></w:p>'
        '<w:p><w:pPr><w:spacing w:before="0" w:after="110"/></w:pPr>'
        '<w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:color w:val="1E293B"/><w:sz w:val="21"/></w:rPr>'
        '<w:t>${_esc(desc)}</w:t></w:r></w:p>';
  }

  static String _inlineImageParagraph(String rId, int docPrId, int cxEmu, int cyEmu, {required bool center}) {
    final jc = center ? '<w:jc w:val="center"/>' : '';
    return '''<w:p><w:pPr>$jc<w:spacing w:before="0" w:after="0"/></w:pPr><w:r><w:drawing>
      <wp:inline distT="0" distB="0" distL="0" distR="0">
        <wp:extent cx="$cxEmu" cy="$cyEmu"/>
        <wp:docPr id="$docPrId" name="Image$docPrId"/>
        <a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
          <a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">
            <pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
              <pic:nvPicPr><pic:cNvPr id="$docPrId" name="Image$docPrId"/><pic:cNvPicPr/></pic:nvPicPr>
              <pic:blipFill><a:blip r:embed="$rId"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>
              <pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cxEmu" cy="$cyEmu"/></a:xfrm>
                <a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>
            </pic:pic>
          </a:graphicData>
        </a:graphic>
      </wp:inline>
    </w:drawing></w:r></w:p>''';
  }
}
