import '../config/date_time_utils.dart';

class AttendanceRecordModel {
  final String recordId;
  final String sessionId;
  final String studentId;
  final String studentName;
  final String rollNumber;
  final String subject;
  final String subjectId;
  final String room;
  final DateTime timestamp;
  final String status; // 'Present' or 'Absent'
  final double confidenceScore;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final bool locationVerified;
  final bool deviceVerified;

  AttendanceRecordModel({
    required this.recordId,
    required this.sessionId,
    required this.studentId,
    required this.studentName,
    required this.rollNumber,
    required this.subject,
    this.subjectId = '',
    this.room = '',
    required this.timestamp,
    required this.status,
    required this.confidenceScore,
    this.latitude = 0.0,
    this.longitude = 0.0,
    required this.distanceMeters,
    required this.locationVerified,
    required this.deviceVerified,
  });

  double get faceConfidence => confidenceScore;

  Map<String, dynamic> toJson() {
    return {
      '_id': recordId.isNotEmpty ? recordId : '${studentId}_$sessionId',
      'recordId': recordId,
      'sessionId': sessionId,
      'studentId': studentId,
      'studentName': studentName,
      'rollNumber': rollNumber,
      'subject': subject,
      'subjectId': subjectId.isNotEmpty ? subjectId : subject,
      'room': room,
      'timestamp': DateTimeUtils.toIsoUtcString(timestamp),
      'status': status,
      'confidenceScore': confidenceScore,
      'faceConfidence':
          confidenceScore > 1.0 ? (confidenceScore / 100.0) : confidenceScore,
      'latitude': latitude,
      'longitude': longitude,
      'distanceMeters': distanceMeters,
      'locationVerified': locationVerified,
      'deviceVerified': deviceVerified,
    };
  }

  factory AttendanceRecordModel.fromJson(Map<String, dynamic> json) {
    final parsedTime = DateTimeUtils.parseToIst(json['timestamp']);

    return AttendanceRecordModel(
      recordId: (json['recordId'] ?? json['_id'] ?? '').toString(),
      sessionId: (json['sessionId'] ?? '').toString(),
      studentId: (json['studentId'] ?? '').toString(),
      studentName: (json['studentName'] ?? json['name'] ?? '').toString(),
      rollNumber: (json['rollNumber'] ?? json['roll_no'] ?? '').toString(),
      subject:
          (json['subject'] ?? json['subjectName'] ?? json['subjectId'] ?? '')
              .toString(),
      subjectId: (json['subjectId'] ?? json['subject'] ?? '').toString(),
      room: (json['room'] ?? '').toString(),
      timestamp: parsedTime,
      status: (json['status'] ?? 'Present').toString(),
      confidenceScore: (json['confidenceScore'] as num?)?.toDouble() ??
          (json['faceConfidence'] as num?)?.toDouble() ??
          1.0,
      latitude: (json['latitude'] ??
                  (json['studentLocation'] is Map
                      ? json['studentLocation']['latitude']
                      : null) as num?)
              ?.toDouble() ??
          0.0,
      longitude: (json['longitude'] ??
                  (json['studentLocation'] is Map
                      ? json['studentLocation']['longitude']
                      : null) as num?)
              ?.toDouble() ??
          0.0,
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0.0,
      locationVerified: json['locationVerified'] == true ||
          json['locationVerified'] == 'true',
      deviceVerified:
          json['deviceVerified'] == true || json['deviceVerified'] == 'true',
    );
  }
}
