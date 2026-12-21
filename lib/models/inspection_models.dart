import 'dart:convert';

enum AnnotationToolType { marker, arrow, circle, square }

class NormPoint {
  final double x;
  final double y;
  const NormPoint(this.x, this.y);

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
  factory NormPoint.fromJson(Map<String, dynamic> j) =>
      NormPoint((j['x'] as num).toDouble(), (j['y'] as num).toDouble());
}

class VectorAnnotation {
  final String id;
  final AnnotationToolType type;
  final List<NormPoint> points;
  final int colorValue;
  final double strokeRatio;

  const VectorAnnotation({
    required this.id,
    required this.type,
    required this.points,
    this.colorValue = 0xFFDC2626,
    this.strokeRatio = 0.009,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'points': points.map((p) => p.toJson()).toList(),
        'colorValue': colorValue,
        'strokeRatio': strokeRatio,
      };

  factory VectorAnnotation.fromJson(Map<String, dynamic> j) => VectorAnnotation(
        id: j['id'] as String,
        type: AnnotationToolType.values.firstWhere((e) => e.name == j['type']),
        points: (j['points'] as List)
            .map((p) => NormPoint.fromJson(p as Map<String, dynamic>))
            .toList(),
        colorValue: j['colorValue'] as int,
        strokeRatio: (j['strokeRatio'] as num).toDouble(),
      );
}

class CompanyProfile {
  final String companyName;
  final String address;
  final String phone;
  final String email;
  final String website;
  final String logoPath;

  const CompanyProfile({
    this.companyName = 'A-CLASS MARINE SURVEY PVT LTD',
    this.address = 'Golden Pearl, Plot No. 93/9/8, Marambal Pada, Vasai-Virar, Maharashtra, India - 401303',
    this.phone = '+91 8237666236 / +91 8087190324',
    this.email = 'info@aclassmarine.com',
    this.website = 'www.aclassmarine.com',
    this.logoPath = '',
  });

  Map<String, dynamic> toMap() => {
        'id': 1,
        'company_name': companyName,
        'address': address,
        'phone': phone,
        'email': email,
        'website': website,
        'logo_path': logoPath,
      };

  factory CompanyProfile.fromMap(Map<String, dynamic> m) => CompanyProfile(
        companyName: (m['company_name'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        email: (m['email'] ?? '') as String,
        website: (m['website'] ?? '') as String,
        logoPath: (m['logo_path'] ?? '') as String,
      );
}

class InspectionReport {
  final String id;
  final String reportTitle;
  final String vesselName;
  final String imoNumber;
  final String vesselPhotoPath;
  final String shipType;
  final String classSociety;
  final String surveyType;
  final String clientName;
  final String portLocation;
  final String inspectionDate;
  final String reportNumber;
  final String jobNumber;
  final String inspectorName;
  final String meansOfAccess;
  final String introLead;
  final String stage1Def;
  final String stage2Def;
  final String stage3Def;
  final String stage4Def;
  final bool supervisorLocked;
  final String updatedAt;

  const InspectionReport({
    required this.id,
    required this.reportTitle,
    required this.vesselName,
    this.imoNumber = '',
    this.vesselPhotoPath = '',
    required this.shipType,
    required this.classSociety,
    required this.surveyType,
    this.clientName = '',
    this.portLocation = '',
    required this.inspectionDate,
    this.reportNumber = '',
    this.jobNumber = '',
    this.inspectorName = '',
    required this.meansOfAccess,
    required this.introLead,
    required this.stage1Def,
    required this.stage2Def,
    required this.stage3Def,
    required this.stage4Def,
    this.supervisorLocked = false,
    required this.updatedAt,
  });

  InspectionReport copyWith({
    bool? supervisorLocked,
    String? updatedAt,
  }) =>
      InspectionReport(
        id: id,
        reportTitle: reportTitle,
        vesselName: vesselName,
        imoNumber: imoNumber,
        vesselPhotoPath: vesselPhotoPath,
        shipType: shipType,
        classSociety: classSociety,
        surveyType: surveyType,
        clientName: clientName,
        portLocation: portLocation,
        inspectionDate: inspectionDate,
        reportNumber: reportNumber,
        jobNumber: jobNumber,
        inspectorName: inspectorName,
        meansOfAccess: meansOfAccess,
        introLead: introLead,
        stage1Def: stage1Def,
        stage2Def: stage2Def,
        stage3Def: stage3Def,
        stage4Def: stage4Def,
        supervisorLocked: supervisorLocked ?? this.supervisorLocked,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'report_title': reportTitle,
        'vessel_name': vesselName,
        'imo_number': imoNumber,
        'vessel_photo_path': vesselPhotoPath,
        'ship_type': shipType,
        'class_society': classSociety,
        'survey_type': surveyType,
        'client_name': clientName,
        'port_location': portLocation,
        'inspection_date': inspectionDate,
        'report_number': reportNumber,
        'job_number': jobNumber,
        'inspector_name': inspectorName,
        'means_of_access': meansOfAccess,
        'intro_lead': introLead,
        'stage1_def': stage1Def,
        'stage2_def': stage2Def,
        'stage3_def': stage3Def,
        'stage4_def': stage4Def,
        'supervisor_locked': supervisorLocked ? 1 : 0,
        'updated_at': updatedAt,
      };

  factory InspectionReport.fromMap(Map<String, dynamic> m) => InspectionReport(
        id: m['id'] as String,
        reportTitle: (m['report_title'] ?? 'PHOTO INSPECTION REPORT') as String,
        vesselName: m['vessel_name'] as String,
        imoNumber: (m['imo_number'] ?? '') as String,
        vesselPhotoPath: (m['vessel_photo_path'] ?? '') as String,
        shipType: m['ship_type'] as String,
        classSociety: m['class_society'] as String,
        surveyType: m['survey_type'] as String,
        clientName: (m['client_name'] ?? '') as String,
        portLocation: (m['port_location'] ?? '') as String,
        inspectionDate: m['inspection_date'] as String,
        reportNumber: (m['report_number'] ?? '') as String,
        jobNumber: (m['job_number'] ?? '') as String,
        inspectorName: (m['inspector_name'] ?? '') as String,
        meansOfAccess: m['means_of_access'] as String,
        introLead: (m['intro_lead'] ?? '') as String,
        stage1Def: m['stage1_def'] as String,
        stage2Def: m['stage2_def'] as String,
        stage3Def: m['stage3_def'] as String,
        stage4Def: m['stage4_def'] as String,
        supervisorLocked: (m['supervisor_locked'] as int? ?? 0) == 1,
        updatedAt: m['updated_at'] as String,
      );
}

class TankSection {
  final String id;
  final String inspectionId;
  final String spaceType; // e.g., W.B.T. No., C.O.T. No., Fore Peak Tank
  final String tankNumber; // e.g., 1..12, -, or custom
  final String side; // PORT, STBD, CENTRE, FWD, AFT, -
  final String displayName; // e.g., W.B.T. NO. 1 PORT
  final String inspectionDate; // DD/MM/YYYY
  final String frameBounds; // optional e.g. FR 10-45

  const TankSection({
    required this.id,
    required this.inspectionId,
    required this.spaceType,
    required this.tankNumber,
    required this.side,
    required this.displayName,
    required this.inspectionDate,
    this.frameBounds = '',
  });

  static String composeDisplayName(String space, String numStr, String side) {
    final parts = <String>[space.trim()];
    if (numStr.trim().isNotEmpty && numStr.trim() != '-') {
      parts.add(numStr.trim());
    }
    if (side.trim().isNotEmpty && side.trim() != '-') {
      parts.add(side.trim());
    }
    return parts.join(' ').toUpperCase();
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'inspection_id': inspectionId,
        'space_type': spaceType,
        'tank_number': tankNumber,
        'side': side,
        'display_name': displayName,
        'inspection_date': inspectionDate,
        'frame_bounds': frameBounds,
      };

  factory TankSection.fromMap(Map<String, dynamic> m) => TankSection(
        id: m['id'] as String,
        inspectionId: m['inspection_id'] as String,
        spaceType: m['space_type'] as String,
        tankNumber: m['tank_number'] as String,
        side: m['side'] as String,
        displayName: m['display_name'] as String,
        inspectionDate: (m['inspection_date'] ?? '') as String,
        frameBounds: (m['frame_bounds'] ?? '') as String,
      );
}

class PhotoEntry {
  final String id;
  final String tankId;
  final int sortOrder;
  final String rawImagePath;
  final String thumbImagePath;
  final String structuralMember; // e.g., Web Frame
  final String memberNumber; // e.g., 45 or FR 40-45
  final String optionalElement; // e.g., Plating, Stiffener, Longitudinal, -
  final String finding; // e.g., Edge thin down, Hole, Crack
  final int qualityStage; // 1, 2, 3, or 4
  final String remarks; // Final caption shown under photo
  final List<VectorAnnotation> annotations;
  final String capturedAt;

  const PhotoEntry({
    required this.id,
    required this.tankId,
    required this.sortOrder,
    required this.rawImagePath,
    required this.thumbImagePath,
    required this.structuralMember,
    required this.memberNumber,
    required this.optionalElement,
    required this.finding,
    required this.qualityStage,
    required this.remarks,
    required this.annotations,
    required this.capturedAt,
  });

  /// Builds a clean Class caption matching PHOTO REPORT.docx:
  /// e.g. "Web Frame No. 45 (Plating): Edge thin down."
  static String buildCaption({
    required String member,
    required String number,
    required String optionalPart,
    required String finding,
  }) {
    final sb = StringBuffer(member.trim());
    if (number.trim().isNotEmpty) {
      sb.write(' No. ${number.trim()}');
    }
    if (optionalPart.trim().isNotEmpty && optionalPart.trim() != '-') {
      sb.write(' (${optionalPart.trim()})');
    }
    if (finding.trim().isNotEmpty) {
      sb.write(': ${finding.trim()}.');
    }
    return sb.toString();
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'tank_id': tankId,
        'sort_order': sortOrder,
        'raw_image_path': rawImagePath,
        'thumb_image_path': thumbImagePath,
        'structural_member': structuralMember,
        'member_number': memberNumber,
        'optional_element': optionalElement,
        'finding': finding,
        'quality_stage': qualityStage,
        'remarks': remarks,
        'annotations_json':
            jsonEncode(annotations.map((a) => a.toJson()).toList()),
        'captured_at': capturedAt,
      };

  factory PhotoEntry.fromMap(Map<String, dynamic> m) {
    final rawJson = (m['annotations_json'] ?? '[]') as String;
    final parsed = (jsonDecode(rawJson) as List)
        .map((e) => VectorAnnotation.fromJson(e as Map<String, dynamic>))
        .toList();
    return PhotoEntry(
      id: m['id'] as String,
      tankId: m['tank_id'] as String,
      sortOrder: m['sort_order'] as int,
      rawImagePath: m['raw_image_path'] as String,
      thumbImagePath: m['thumb_image_path'] as String,
      structuralMember: m['structural_member'] as String,
      memberNumber: (m['member_number'] ?? '') as String,
      optionalElement: (m['optional_element'] ?? '-') as String,
      finding: (m['finding'] ?? '') as String,
      qualityStage: m['quality_stage'] as int,
      remarks: m['remarks'] as String,
      annotations: parsed,
      capturedAt: m['captured_at'] as String,
    );
  }
}
