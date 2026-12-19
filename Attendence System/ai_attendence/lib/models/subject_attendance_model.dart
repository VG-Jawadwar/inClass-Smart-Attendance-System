class SubjectAttendanceModel {
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final int present;
  final int absent;
  final int total;
  final double attendancePercentage;

  SubjectAttendanceModel({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.present,
    required this.absent,
    required this.total,
    required this.attendancePercentage,
  });

  String get statusLabel {
    if (attendancePercentage >= 85.0) return "Good Attendance";
    if (attendancePercentage >= 75.0) return "Warning";
    return "Low Attendance";
  }

  Map<String, dynamic> toJson() {
    return {
      'subjectId': subjectId,
      'subjectName': subjectName,
      'subjectCode': subjectCode,
      'present': present,
      'absent': absent,
      'total': total,
      'attendancePercentage': attendancePercentage,
      'statusLabel': statusLabel,
    };
  }

  factory SubjectAttendanceModel.fromJson(Map<String, dynamic> json) {
    return SubjectAttendanceModel(
      subjectId: (json['subjectId'] ?? json['_id'] ?? '').toString(),
      subjectName: (json['subjectName'] ?? json['name'] ?? json['subject'] ?? 'Subject').toString(),
      subjectCode: (json['subjectCode'] ?? json['code'] ?? '').toString(),
      present: (json['present'] as num?)?.toInt() ?? 0,
      absent: (json['absent'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toInt() ?? 0,
      attendancePercentage: (json['attendancePercentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AttendanceSummaryModel {
  final int present;
  final int absent;
  final int total;
  final double percentage;

  AttendanceSummaryModel({
    required this.present,
    required this.absent,
    required this.total,
    required this.percentage,
  });

  String get statusLabel {
    if (percentage >= 85.0) return "Good Attendance";
    if (percentage >= 75.0) return "Warning";
    return "Low Attendance";
  }

  Map<String, dynamic> toJson() {
    return {
      'present': present,
      'absent': absent,
      'total': total,
      'percentage': percentage,
      'statusLabel': statusLabel,
    };
  }

  factory AttendanceSummaryModel.fromJson(Map<String, dynamic> json) {
    return AttendanceSummaryModel(
      present: (json['present'] as num?)?.toInt() ?? 0,
      absent: (json['absent'] as num?)?.toInt() ?? 0,
      total: (json['total'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
