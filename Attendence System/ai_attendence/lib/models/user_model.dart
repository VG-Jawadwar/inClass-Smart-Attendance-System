enum UserRole { student, faculty }

class UserModel {
  final String id;
  final String name;
  final String email;
  final String mobile;
  final UserRole role;
  
  // Student Specific Fields
  final String? rollNumber;
  final String? course;
  final String? year; // FE, SE, TE, BE
  final String? division; // A, B, C
  final String? studentClass;
  final String? department;
  final String? studentId;
  final List<String>? faceImageUrls;
  final bool isFaceRegistered;
  final bool isDeviceBound;
  final String? boundDeviceId;
  final bool isActive;

  // Faculty Specific Fields
  final String? facultyId;
  final String? designation;
  final List<String>? subjectsHandled;

  bool get isFaculty => role == UserRole.faculty;
  bool get isStudent => role == UserRole.student;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.mobile,
    required this.role,
    this.rollNumber,
    this.course,
    this.year,
    this.division,
    this.studentClass,
    this.department,
    this.studentId,
    this.faceImageUrls,
    this.isFaceRegistered = false,
    this.isDeviceBound = false,
    this.boundDeviceId,
    this.isActive = true,
    this.facultyId,
    this.designation,
    this.subjectsHandled,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      '_id': id,
      'name': name,
      'email': email,
      'mobile': mobile,
      'role': role.name,
      'rollNumber': rollNumber,
      'course': course,
      'year': year,
      'division': division,
      'studentClass': studentClass,
      'department': department,
      'studentId': studentId,
      'faceImageUrls': faceImageUrls,
      'isFaceRegistered': isFaceRegistered,
      'isDeviceBound': isDeviceBound,
      'boundDeviceId': boundDeviceId,
      'deviceId': boundDeviceId,
      'isActive': isActive,
      'facultyId': facultyId,
      'designation': designation,
      'subjectsHandled': subjectsHandled,
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawRole = (json['role'] ?? '').toString().toLowerCase();
    final hasFacultyProps = json['facultyId'] != null ||
        json['designation'] != null ||
        json['subjectIds'] != null;
    final role = (rawRole == 'faculty' || hasFacultyProps)
        ? UserRole.faculty
        : UserRole.student;

    final roll = (json['rollNumber'] ?? json['roll_no'] ?? json['roll'] ?? '').toString();
    final year = (json['year'] ?? '').toString();
    final div = (json['division'] ?? json['div'] ?? '').toString();
    final dept = (json['department'] ?? json['branch'] ?? json['dept'] ?? '').toString();
    final stuId = (json['studentId'] ?? json['_id'] ?? json['id'] ?? '').toString();

    String? derivedClass = json['studentClass']?.toString();
    if ((derivedClass == null || derivedClass.isEmpty) && year.isNotEmpty && div.isNotEmpty) {
      derivedClass = "$year-$div";
    }

    final rawSubjects = json['subjectIds'] ?? json['subjectsHandled'];
    List<String>? parsedSubjects;
    if (rawSubjects is List) {
      parsedSubjects = rawSubjects.map((e) => e.toString()).toList();
    }

    final defaultName = role == UserRole.faculty ? 'Faculty Member' : 'Student';

    return UserModel(
      id: (json['_id'] ?? json['id'] ?? stuId).toString(),
      name: (json['name'] ?? json['fullName'] ?? defaultName).toString(),
      email: (json['email'] ?? '').toString(),
      mobile: (json['mobile'] ?? json['phone'] ?? '').toString(),
      role: role,
      rollNumber: roll.isNotEmpty ? roll : null,
      course: (json['course'] ?? json['degree'] ?? '').toString().isNotEmpty ? (json['course'] ?? json['degree']).toString() : null,
      year: year.isNotEmpty ? year : null,
      division: div.isNotEmpty ? div : null,
      studentClass: derivedClass,
      department: dept.isNotEmpty ? dept : null,
      studentId: stuId.isNotEmpty ? stuId : null,
      faceImageUrls: json['faceImageUrls'] is List
          ? (json['faceImageUrls'] as List).map((e) => e.toString()).toList()
          : null,
      isFaceRegistered: json['isFaceRegistered'] == true || json['isFaceRegistered'] == 'true',
      isDeviceBound: json['isDeviceBound'] == true || json['isDeviceBound'] == 'true',
      boundDeviceId: (json['boundDeviceId'] ?? json['deviceId'])?.toString(),
      isActive: json['isActive'] != false && json['isActive'] != 'false',
      facultyId: (json['facultyId'] ?? (role == UserRole.faculty ? (json['_id'] ?? json['id']) : null))?.toString(),
      designation: json['designation']?.toString(),
      subjectsHandled: parsedSubjects,
    );
  }
}
