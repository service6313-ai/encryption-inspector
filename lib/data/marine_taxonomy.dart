/// Master marine inspection dictionaries aligned 1:1 with:
/// - photo app.xlsx (Space/Tank, Numbers 1-12, Side, Structural Members, Optional, Finding)
/// - PHOTO REPORT (1).docx & DEMO PHOTO REPORT.pdf (4-stage corrosion guide)
/// - Kaizen NDT UTG Training Manual & 8 Hull Structural Cross-Section Schematics
class MarineTaxonomy {
  static const List<String> reportTitles = [
    'PHOTO INSPECTION REPORT',
    'STEEL ESTIMATION REPORT',
    'TANK CONDITION INSPECTION REPORT',
    'CLOSE-UP VISUAL SURVEY REPORT',
  ];

  static const List<String> shipTypes = [
    'Container Vessel',
    'Bulk Carrier (Single Side)',
    'Bulk Carrier (Double Hull)',
    'Oil Tanker (Double Hull)',
    'Oil Tanker (Single Hull)',
    'Chemical Tanker',
    'LNG Carrier',
    'General Dry Cargo Ship',
    'Offshore Supply Vessel (OSV)',
    'Passenger Vessel',
    'Mobile Offshore Drilling Unit (MODU)',
    'Fishing Vessel',
    'High Speed Craft',
  ];

  static const List<String> classSocieties = [
    'ABS - American Bureau of Shipping',
    'DNV - Det Norske Veritas',
    'BV - Bureau Veritas',
    'LRS - Lloyds Register of Shipping',
    'NKK - Nippon Kaiji Kyokai (ClassNK)',
    'IRS - Indian Register of Shipping',
    'RINA - Registro Italiano Navale',
    'GL - Germanischer Lloyd',
  ];

  static const List<String> surveyTypes = [
    'Special Survey',
    'Intermediate Survey',
    'Annual Survey',
    'CAP Survey',
    'CAS Survey',
    'Close-Up Visual Inspection',
    'UTM & Steel Estimation Survey',
  ];

  static const List<String> meansOfAccess = [
    'Staging / Scaffolding',
    'Rafting',
    'Portable Ladders',
    'Rope Access',
    'Direct Access / Tank Floor',
  ];

  // Exact Space / Tank list from photo app.xlsx
  static const List<String> spaceTankTypes = [
    'W.B.T. No.',
    'C.O.T. No.',
    'F.W.T. No.',
    'Cargo Hold No.',
    'Fore Peak Tank',
    'Aft Peak Tank',
    'Engine Room',
    'Pump Room',
    'Void Space',
    'Main Deck',
    'Superstructural Deck',
    'Hatch Cover',
    'Hatch Cover Internals',
    'Side Hatch Coaming',
    'Aft Hatch Coaming',
    'Fwd Hatch Coaming',
    'Side Shell',
    'Bottom Shell',
  ];

  /// Spaces that do NOT typically require a tank number or Port/Stbd side.
  static const Set<String> singleSpaces = {
    'Fore Peak Tank',
    'Aft Peak Tank',
    'Engine Room',
    'Pump Room',
    'Void Space',
    'Main Deck',
    'Superstructural Deck',
  };

  // Exact Tank Numbers from photo app.xlsx (1 to 12 + '-')
  static const List<String> tankNumbers = [
    '1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12', '-',
  ];

  // Exact Sides from photo app.xlsx
  static const List<String> tankSides = [
    'PORT',
    'STBD',
    'CENTRE',
    'FWD',
    'AFT',
    '-',
  ];

  // Core 8 Structural Members from photo app.xlsx (pinned as 1-tap quick chips)
  static const List<String> coreStructuralMembers = [
    'Web Frame',
    'Trans. Bhd',
    'Horizontal Stringer',
    'Longitudinal Bhd',
    'Trans. Floor',
    'Sloping Plate',
    'Hopper Tank Sloping Plate',
    'Inner Bottom',
  ];

  // Full Structural Members list (Core 8 first, followed by 8 hull schematics)
  static const List<String> structuralMembers = [
    'Web Frame',
    'Trans. Bhd',
    'Horizontal Stringer',
    'Longitudinal Bhd',
    'Trans. Floor',
    'Sloping Plate',
    'Hopper Tank Sloping Plate',
    'Inner Bottom',
    'Wing Ballast Space',
    'Double Bottom Ballast Space',
    'Vertical Web in Wing Ballast Tank',
    'Horizontal Girder in Wing Ballast Tank',
    'Corrugated Transverse Bulkhead',
    'Topside Tank Web Frame',
    'Topside Tank Sloping Plating',
    'Hopper Transverse Web Frame',
    'Bottom Shell Plating',
    'Side Shell Plating',
    'Deck Plating',
    'Upper Stool / Shelf Plate',
    'Lower Stool / Shedder Plate',
    'Gusset Plate',
    'End Bracket / Bracket Toe',
    'Tripping / Backing Bracket',
    'Collar Plate / Cut-out',
    'Bilge Plating',
    'Hatch Coaming',
    'Hatch Cover',
    'Stiffener / Longitudinal',
    'General Overview',
  ];

  // Quick 1-tap Optional Element chips
  static const List<String> optionalElements = [
    '-',
    'Plating',
    'Stiffener',
    'Longitudinal',
    'Bracket',
    'Weld Seam',
    'Collar Plate',
    'Anode',
    'Piping / Valve',
    'Fittings',
  ];

  // Exact Findings column from photo app.xlsx + report examples
  static const List<String> findings = [
    'Edge thin down',
    'Hole',
    'Crack',
    'Wasted',
    'Deep Pitting',
    'Dent',
    'Coating breakdown',
    'Found Corrosion',
    'Buckled',
    'Progressing (spot) corrosion',
    'Doubler fitted',
    'Intact / No defect observed',
  ];

  static const String defaultIntroLead =
      'This document aims to improve understanding during condition inspections of vessels. '
      'It provides guidelines on rating observations and determining their acceptability. '
      'Corrosion, a primary issue, is examined to establish when it becomes unacceptable. '
      'The document aligns with industry practices to offer a common viewpoint.\n\n'
      'Visible corrosion suggests the need for maintenance. Early intervention simplifies '
      'correction methods like brushing and painting, while advanced corrosion requires more '
      'complex and costly repairs.\n\n'
      'In this respect we have divided corrosion into four (4) stages, where stage 3 and 4 '
      'are outside acceptable limits.';

  static const Map<int, String> stageLabels = {
    1: 'superficial',
    2: 'progressing',
    3: 'excessive',
    4: 'wastage',
  };

  // Exact 4-Stage definitions from PHOTO REPORT.docx & DEMO PHOTO REPORT.pdf
  static const Map<int, String> defaultStageDefinitions = {
    1: 'In this stage there is only superficial, often atmospheric rust evident, which can easily be brushed off. The rust development, having a light brown colour, does not affect the strength or functionality of the structure and maintenance can be done by the crew whilst the vessel is in operations.',
    2: 'There is development of rust, often of darker colour. Incidental small, loose rust scales are found in way of the object which have parted from the item, but this is limited. Action is required to arrest the corrosion in order to avoid aggravation. Normally maintenance can still be done by the crew as part of the normal maintenance regime.',
    3: 'There is development of rust which is dark brown discoloured. Loose rust scales are present on / in way of the structure. Maintenance has become more extensive and time consuming and if the rust is spread over a large area, shore assistance or employment of additional crew may be needed.',
    4: 'Material is lost, and the functionality of the structure is adversely affected. The structure may be wasted and/or holed and laminar corrosion is evident. Maintenance has become extensive and time consuming and is likely to require shore assistance when spread out over a large area.',
  };

  static bool isStageCritical(int stage) => stage >= 3;

  /// Distinct color per stage for photo boundaries, top-left dots & stage labels:
  /// Stage 1: Green | Stage 2: Amber | Stage 3: Orange-Red | Stage 4: Crimson Red
  static int stageColorInt(int stage) {
    switch (stage) {
      case 1:
        return 0xFF16A34A; // Green
      case 2:
        return 0xFFD97706; // Amber / Gold
      case 3:
        return 0xFFEA580C; // Orange-Red
      case 4:
      default:
        return 0xFFDC2626; // Crimson Red
    }
  }

  static String stageColorHex(int stage) {
    switch (stage) {
      case 1:
        return '16A34A';
      case 2:
        return 'D97706';
      case 3:
        return 'EA580C';
      case 4:
      default:
        return 'DC2626';
    }
  }
}
