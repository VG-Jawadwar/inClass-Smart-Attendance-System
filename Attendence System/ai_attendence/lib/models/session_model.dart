import '../config/date_time_utils.dart';

enum SessionStatus { upcoming, active, expired, closed }

class AttendanceSessionModel {
  final String sessionId;
  final String facultyId;
  final String facultyName;
  final String subject;
  final String subjectId;
  final String branch;
  final String year; // FE, SE, TE, BE
  final String division; // A, B, C
  final String room; // e.g. A-201
  final DateTime startTime;
  final DateTime endTime;
  final String status; // 'active', 'expired', 'closed'
  
  // Dynamic Location captured by Faculty
  final double latitude;
  final double longitude;
  final double locationAccuracy;
  final DateTime locationCapturedAt;
  final double allowedRadiusMeters;

  AttendanceSessionModel({
    required this.sessionId,
    required this.facultyId,
    required this.facultyName,
    required this.subject,
    this.subjectId = '',
    required this.branch,
    required this.year,
    required this.division,
    required this.room,
    required this.startTime,
    required this.endTime,
    this.status = 'active',
    required this.latitude,
    required this.longitude,
    required this.locationAccuracy,
    required this.locationCapturedAt,
    this.allowedRadiusMeters = 100.0,
  });

  /// Dynamic lifecycle calculation based on start/end time (IST)
  SessionStatus get calculatedStatus {
    final s = status.trim().toLowerCase();
    if (s == 'closed' || s == 'cancelled') return SessionStatus.closed;

    final now = DateTimeUtils.nowIst();
    if (now.isBefore(startTime)) {
      return SessionStatus.upcoming;
    } else if (now.isAfter(endTime)) {
      return SessionStatus.expired;
    } else {
      return SessionStatus.active;
    }
  }

  bool get isCurrentlyActive => calculatedStatus == SessionStatus.active;

  String get timeSlot {
    final startHour = startTime.hour % 12 == 0 ? 12 : startTime.hour % 12;
    final startMin = startTime.minute.toString().padLeft(2, '0');
    final startAmPm = startTime.hour >= 12 ? 'PM' : 'AM';

    final endHour = endTime.hour % 12 == 0 ? 12 : endTime.hour % 12;
    final endMin = endTime.minute.toString().padLeft(2, '0');
    final endAmPm = endTime.hour >= 12 ? 'PM' : 'AM';

    return "$startHour:$startMin $startAmPm – $endHour:$endMin $endAmPm";
  }

  static String normalizeDepartment(
    String raw,
    List<String> canonicalOptions,
  ) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    for (final opt in canonicalOptions) {
      if (opt.toLowerCase() == trimmed.toLowerCase()) return opt;
    }
    for (final opt in canonicalOptions) {
      if (departmentsMatch(opt, trimmed)) return opt;
    }
    return trimmed;
  }

  static bool departmentsMatch(String a, String b) {
    final b1 = a.trim().toLowerCase();
    final b2 = b.trim().toLowerCase();
    if (b1.isEmpty || b2.isEmpty) return true;
    if (b1 == b2 || b1.contains(b2) || b2.contains(b1)) return true;

    bool isComp(String s) =>
        s.contains('comp') || s == 'cs' || s == 'cse' || s == 'ce';
    bool isIt(String s) =>
        s == 'it' || s.contains('information tech') || s.contains('info tech');
    bool isAids(String s) =>
        s.contains('ai & ds') ||
        s.contains('ai&ds') ||
        s.contains('ai & data science') ||
        s.contains('data science') ||
        s == 'aids' ||
        s.contains('artificial intelligence');
    bool isEntc(String s) =>
        s.contains('electronics') ||
        s.contains('telecomm') ||
        s == 'entc' ||
        s == 'e&tc' ||
        s == 'extc';
    bool isMech(String s) => s.contains('mech');
    bool isCivil(String s) => s.contains('civil');
    bool isElectrical(String s) => s.contains('electrical');
    bool isChemical(String s) => s.contains('chem');
    bool isInstrumentation(String s) => s.contains('instrument');

    if (isComp(b1) && isComp(b2)) return true;
    if (isIt(b1) && isIt(b2)) return true;
    if (isAids(b1) && isAids(b2)) return true;
    if (isEntc(b1) && isEntc(b2)) return true;
    if (isMech(b1) && isMech(b2)) return true;
    if (isCivil(b1) && isCivil(b2)) return true;
    if (isElectrical(b1) && isElectrical(b2)) return true;
    if (isChemical(b1) && isChemical(b2)) return true;
    if (isInstrumentation(b1) && isInstrumentation(b2)) return true;
    return false;
  }

  static bool yearsMatch(String a, String b) {
    final y1 = a.trim().toLowerCase();
    final y2 = b.trim().toLowerCase();
    if (y1.isEmpty || y2.isEmpty) return true;
    if (y1 == y2) return true;
    if ((y1 == 'fe' || y1.contains('first')) && (y2 == 'fe' || y2.contains('first'))) return true;
    if ((y1 == 'se' || y1.contains('second')) && (y2 == 'se' || y2.contains('second'))) return true;
    if ((y1 == 'te' || y1.contains('third')) && (y2 == 'te' || y2.contains('third'))) return true;
    if ((y1 == 'be' || y1.contains('final') || y1.contains('fourth')) &&
        (y2 == 'be' || y2.contains('final') || y2.contains('fourth'))) return true;
    return false;
  }

  bool isEligibleForStudent({
    required String? studentYear,
    required String? studentBranch,
    required String? studentDivision,
  }) {
    if (studentYear != null && studentYear.trim().isNotEmpty && year.trim().isNotEmpty) {
      if (!yearsMatch(year, studentYear)) {
        return false;
      }
    }

    if (studentDivision != null && studentDivision.trim().isNotEmpty && division.trim().isNotEmpty) {
      if (division.trim().toLowerCase() != studentDivision.trim().toLowerCase()) {
        return false;
      }
    }

    if (studentBranch != null && studentBranch.trim().isNotEmpty && branch.trim().isNotEmpty) {
      if (!departmentsMatch(branch, studentBranch)) {
        return false;
      }
    }

    return true;
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': sessionId,
      'sessionId': sessionId,
      'facultyId': facultyId,
      'facultyName': facultyName,
      'subject': subject,
      'subjectId': subjectId,
      'branch': branch,
      'year': year,
      'division': division,
      'room': room,
      'startTime': DateTimeUtils.toIsoUtcString(startTime),
      'endTime': DateTimeUtils.toIsoUtcString(endTime),
      'status': status,
      'latitude': latitude,
      'longitude': longitude,
      'locationAccuracy': locationAccuracy,
      'locationCapturedAt': DateTimeUtils.toIsoUtcString(locationCapturedAt),
      'allowedRadiusMeters': allowedRadiusMeters,
    };
  }

  factory AttendanceSessionModel.fromJson(Map<String, dynamic> json) {
    final nowIst = DateTimeUtils.nowIst();
    final parsedStart = DateTimeUtils.parseToIst(json['startTime'], fallback: nowIst);
    final parsedEnd = DateTimeUtils.parseToIst(
      json['endTime'],
      fallback: nowIst.add(const Duration(hours: 1)),
    );
    final parsedCaptured = DateTimeUtils.parseToIst(
      json['locationCapturedAt'],
      fallback: nowIst,
    );

    final loc = json['location'] is Map ? json['location'] as Map : null;
    final lat = (json['latitude'] ?? loc?['latitude'] as num?)?.toDouble() ?? 0.0;
    final lng = (json['longitude'] ?? loc?['longitude'] as num?)?.toDouble() ?? 0.0;

    return AttendanceSessionModel(
      sessionId: (json['sessionId'] ?? json['_id'] ?? '').toString(),
      facultyId: (json['facultyId'] ?? '').toString(),
      facultyName: (json['facultyName'] ?? '').toString(),
      subject: (json['subject'] ?? json['subjectName'] ?? json['subjectId'] ?? '').toString(),
      subjectId: (json['subjectId'] ?? json['subject'] ?? '').toString(),
      branch: (json['branch'] ?? json['department'] ?? '').toString(),
      year: (json['year'] ?? '').toString(),
      division: (json['division'] ?? '').toString(),
      room: (json['room'] ?? '').toString(),
      startTime: parsedStart,
      endTime: parsedEnd,
      status: (json['status'] ?? 'active').toString(),
      latitude: lat,
      longitude: lng,
      locationAccuracy: (json['locationAccuracy'] as num?)?.toDouble() ?? 10.0,
      locationCapturedAt: parsedCaptured,
      allowedRadiusMeters: (json['allowedRadiusMeters'] as num?)?.toDouble() ?? 100.0,
    );
  }
}
