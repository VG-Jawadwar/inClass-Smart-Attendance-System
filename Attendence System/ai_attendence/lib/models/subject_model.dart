import '../config/date_time_utils.dart';

class SubjectModel {
  final String id;
  final String subjectId;
  final String subjectCode;
  final String subjectName;
  final String department;
  final String year;
  final int semester;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  SubjectModel({
    required this.id,
    required this.subjectId,
    required this.subjectCode,
    required this.subjectName,
    required this.department,
    required this.year,
    this.semester = 1,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  factory SubjectModel.fromJson(Map<String, dynamic> json) {
    return SubjectModel(
      id: (json['_id'] ?? json['subjectId'] ?? '').toString(),
      subjectId: (json['subjectId'] ?? json['_id'] ?? '').toString(),
      subjectCode: (json['subjectCode'] ?? json['code'] ?? '').toString(),
      subjectName: (json['subjectName'] ?? json['name'] ?? json['subject'] ?? '').toString(),
      department: (json['department'] ?? json['branch'] ?? '').toString(),
      year: (json['year'] ?? '').toString(),
      semester: json['semester'] is int
          ? json['semester']
          : int.tryParse(json['semester']?.toString() ?? '1') ?? 1,
      isActive: json['isActive'] ?? true,
      createdAt: json['createdAt'] != null
          ? DateTimeUtils.parseToIst(json['createdAt'])
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTimeUtils.parseToIst(json['updatedAt'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'subjectId': subjectId,
      'subjectCode': subjectCode,
      'subjectName': subjectName,
      'department': department,
      'year': year,
      'semester': semester,
      'isActive': isActive,
      'createdAt': createdAt != null ? DateTimeUtils.toIsoUtcString(createdAt!) : null,
      'updatedAt': updatedAt != null ? DateTimeUtils.toIsoUtcString(updatedAt!) : null,
    };
  }
}
