import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../models/user_model.dart';
import '../../models/session_model.dart';
import '../../models/attendance_record.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/status_chip.dart';

class StudentDetailsScreen extends StatefulWidget {
  final UserModel student;
  final UserModel? facultyUser;

  const StudentDetailsScreen({
    super.key,
    required this.student,
    this.facultyUser,
  });

  @override
  State<StudentDetailsScreen> createState() => _StudentDetailsScreenState();
}

class _StudentDetailsScreenState extends State<StudentDetailsScreen> {
  bool _isLoading = true;
  List<AttendanceSessionModel> _sessions = [];
  List<AttendanceRecordModel> _records = [];
  Map<String, String> _subjectMap = {};

  // Filters
  String _selectedSubject = 'All Subjects';
  String _selectedStatus = 'All'; // 'All', 'Present', 'Absent'
  String _selectedDatePreset =
      'All Time'; // 'All Time', 'This Month', 'Last Month', 'This Week', 'Today', 'Custom'
  DateTimeRange? _customDateRange;

  // Processing set for asynchronous mark/unmark actions
  final Set<String> _processingSessionIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      final futures = await Future.wait([
        MongoDbService.getSubjectMap(forceRefresh: true),
        MongoDbService.getSessionsForStudentClass(
          year: widget.student.year ?? '',
          division: widget.student.division ?? '',
          department: widget.student.department,
        ),
        MongoDbService.getRecordsForStudent(
          rollNumber: widget.student.rollNumber ?? '',
          studentId: widget.student.studentId ?? widget.student.id,
          id: widget.student.id,
        ),
      ]);

      final subMap = futures[0] as Map<String, String>;
      final sessList = futures[1] as List<AttendanceSessionModel>;
      final recList = futures[2] as List<AttendanceRecordModel>;

      if (mounted) {
        setState(() {
          _subjectMap = subMap;
          _sessions = sessList;
          _records = recList;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[StudentDetailsScreen] _loadData error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _resolveSubjectName(String subIdOrName, [String? subId]) {
    if (subIdOrName.trim().isEmpty && (subId == null || subId.trim().isEmpty)) {
      return 'General Lecture';
    }
    final key1 = subIdOrName.trim();
    if (_subjectMap.containsKey(key1)) return _subjectMap[key1]!;
    if (_subjectMap.containsKey(key1.toLowerCase()))
      return _subjectMap[key1.toLowerCase()]!;
    if (_subjectMap.containsKey(key1.toUpperCase()))
      return _subjectMap[key1.toUpperCase()]!;

    if (subId != null && subId.trim().isNotEmpty) {
      final key2 = subId.trim();
      if (_subjectMap.containsKey(key2)) return _subjectMap[key2]!;
      if (_subjectMap.containsKey(key2.toLowerCase()))
        return _subjectMap[key2.toLowerCase()]!;
      if (_subjectMap.containsKey(key2.toUpperCase()))
        return _subjectMap[key2.toUpperCase()]!;
    }
    return subIdOrName;
  }

  bool _isFacultyAuthorizedForSession(AttendanceSessionModel session) {
    final fac = widget.facultyUser;
    if (fac == null) return true;

    final facId = (fac.facultyId ?? fac.id).trim().toLowerCase();
    final sessFacId = session.facultyId.trim().toLowerCase();

    // Check facultyId match
    if (facId.isNotEmpty &&
        sessFacId.isNotEmpty &&
        (facId == sessFacId || sessFacId.contains(facId))) {
      return true;
    }

    // Check subject ownership
    if (fac.subjectsHandled != null && fac.subjectsHandled!.isNotEmpty) {
      final subLower = session.subject.toLowerCase();
      final subIdLower = session.subjectId.toLowerCase();
      for (final s in fac.subjectsHandled!) {
        final sLower = s.toLowerCase();
        if (sLower == subLower || sLower == subIdLower) return true;
      }
    }

    // Fallback: allow management if no restrictions defined
    return fac.subjectsHandled == null || fac.subjectsHandled!.isEmpty;
  }

  // ─────────────────────────────────────────────
  // MANUAL ATTENDANCE: MARK
  // ─────────────────────────────────────────────
  Future<void> _confirmAndMarkAttendance(AttendanceSessionModel session) async {
    final subName = _resolveSubjectName(session.subject, session.subjectId);
    final dateStr = DateFormat('dd MMM yyyy').format(session.startTime);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Mark Attendance"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Mark attendance for ${widget.student.name}?",
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 12),
            Text("• Subject: $subName", style: const TextStyle(fontSize: 13)),
            Text("• Date: $dateStr", style: const TextStyle(fontSize: 13)),
            Text("• Time: ${session.timeSlot}",
                style: const TextStyle(fontSize: 13)),
            if (session.room.isNotEmpty)
              Text("• Room: ${session.room}",
                  style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 14),
            const Text(
              "This will insert a verified attendance record directly into the database.",
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.presentGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Mark Present"),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _processingSessionIds.add(session.sessionId));

    final success = await MongoDbService.markStudentAttendance(
      studentId: widget.student.studentId ?? widget.student.id,
      rollNumber: widget.student.rollNumber ?? '',
      studentName: widget.student.name,
      sessionId: session.sessionId,
      subjectId:
          session.subjectId.isNotEmpty ? session.subjectId : session.subject,
      subjectName: subName,
      room: session.room,
    );

    setState(() => _processingSessionIds.remove(session.sessionId));

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Attendance marked successfully ✓"),
          backgroundColor: AppTheme.presentGreen,
        ),
      );
      await _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Attendance is already marked for this session."),
          backgroundColor: Color(0xFFF59E0B),
        ),
      );
    }
  }

  // ─────────────────────────────────────────────
  // MANUAL ATTENDANCE: UNMARK
  // ─────────────────────────────────────────────
  Future<void> _confirmAndUnmarkAttendance(
      AttendanceSessionModel session) async {
    final subName = _resolveSubjectName(session.subject, session.subjectId);
    final dateStr = DateFormat('dd MMM yyyy').format(session.startTime);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Unmark Attendance"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Are you sure you want to unmark attendance for ${widget.student.name}?",
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 12),
            Text("• Subject: $subName", style: const TextStyle(fontSize: 13)),
            Text("• Date: $dateStr", style: const TextStyle(fontSize: 13)),
            Text("• Time: ${session.timeSlot}",
                style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.absentBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "Warning: This will remove the attendance record. The student's status for this session will become Absent.",
                style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.absentRed,
                    fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.absentRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Unmark (Set Absent)"),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _processingSessionIds.add(session.sessionId));

    final success = await MongoDbService.unmarkStudentAttendance(
      studentId: widget.student.studentId ?? widget.student.id,
      rollNumber: widget.student.rollNumber ?? '',
      sessionId: session.sessionId,
    );

    setState(() => _processingSessionIds.remove(session.sessionId));

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Attendance unmarked successfully ✓"),
          backgroundColor: AppTheme.primaryBlue,
        ),
      );
      await _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Unable to unmark attendance. Please try again."),
          backgroundColor: AppTheme.absentRed,
        ),
      );
    }
  }

  // ─────────────────────────────────────────────
  // FILTERING LOGIC
  // ─────────────────────────────────────────────
  List<AttendanceSessionModel> _getFilteredSessions(
      Map<String, AttendanceRecordModel> recordBySessId) {
    final now = DateTime.now();

    return _sessions.where((s) {
      // 1. Subject filter
      if (_selectedSubject != 'All Subjects') {
        final resolved = _resolveSubjectName(s.subject, s.subjectId);
        if (resolved != _selectedSubject &&
            s.subject != _selectedSubject &&
            s.subjectId != _selectedSubject) {
          return false;
        }
      }

      // 2. Status filter
      final isPresent = recordBySessId.containsKey(s.sessionId) &&
          recordBySessId[s.sessionId]!.status.toLowerCase() == 'present';

      if (_selectedStatus == 'Present' && !isPresent) return false;
      if (_selectedStatus == 'Absent' && isPresent) return false;

      // 3. Date range filter
      final sDate = s.startTime;
      if (_selectedDatePreset == 'Today') {
        if (sDate.year != now.year ||
            sDate.month != now.month ||
            sDate.day != now.day) {
          return false;
        }
      } else if (_selectedDatePreset == 'This Week') {
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        final start =
            DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        if (sDate.isBefore(start)) return false;
      } else if (_selectedDatePreset == 'This Month') {
        if (sDate.year != now.year || sDate.month != now.month) return false;
      } else if (_selectedDatePreset == 'Last Month') {
        final lastMonthDate = DateTime(now.year, now.month - 1, 1);
        final endOfLastMonth = DateTime(now.year, now.month, 0, 23, 59, 59);
        if (sDate.isBefore(lastMonthDate) || sDate.isAfter(endOfLastMonth))
          return false;
      } else if (_selectedDatePreset == 'Custom' && _customDateRange != null) {
        final start = DateTime(_customDateRange!.start.year,
            _customDateRange!.start.month, _customDateRange!.start.day);
        final end = DateTime(_customDateRange!.end.year,
            _customDateRange!.end.month, _customDateRange!.end.day, 23, 59, 59);
        if (sDate.isBefore(start) || sDate.isAfter(end)) return false;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final stu = widget.student;

    // Build lookup map for records
    final recordBySessId = <String, AttendanceRecordModel>{};
    for (final r in _records) {
      if (r.sessionId.isNotEmpty) {
        recordBySessId[r.sessionId] = r;
      }
    }

    // Applicable conducted sessions (total conducted lectures for this student's class)
    final now = DateTime.now();
    final applicableConducted = _sessions.where((s) {
      return s.endTime.isBefore(now) ||
          s.calculatedStatus == SessionStatus.expired ||
          s.calculatedStatus == SessionStatus.closed ||
          recordBySessId.containsKey(s.sessionId);
    }).toList();

    final totalConducted = applicableConducted.length;

    // Count present
    final presentCount = applicableConducted.where((s) {
      final rec = recordBySessId[s.sessionId];
      return rec != null && rec.status.toLowerCase() == 'present';
    }).length;

    final absentCount =
        totalConducted >= presentCount ? totalConducted - presentCount : 0;
    final overallPct =
        totalConducted > 0 ? (presentCount / totalConducted) * 100.0 : 0.0;
    final isGoodAttendance = overallPct >= 85.0;

    // Subject-wise attendance calculation
    final Map<String, List<AttendanceSessionModel>> sessionsBySubject = {};
    for (final s in applicableConducted) {
      final subName = _resolveSubjectName(s.subject, s.subjectId);
      sessionsBySubject.putIfAbsent(subName, () => []).add(s);
    }

    final subjectStats = sessionsBySubject.entries.map((entry) {
      final subName = entry.key;
      final subSessions = entry.value;
      final subPresent = subSessions.where((s) {
        final rec = recordBySessId[s.sessionId];
        return rec != null && rec.status.toLowerCase() == 'present';
      }).length;
      final subTotal = subSessions.length;
      final subAbsent = subTotal >= subPresent ? subTotal - subPresent : 0;
      final subPct = subTotal > 0 ? (subPresent / subTotal) * 100.0 : 0.0;
      return {
        'name': subName,
        'present': subPresent,
        'absent': subAbsent,
        'total': subTotal,
        'pct': subPct,
      };
    }).toList();

    // Filtered sessions for history
    final filteredSessions = _getFilteredSessions(recordBySessId);

    // List of distinct subject names for filter
    final distinctSubjects = ['All Subjects', ...sessionsBySubject.keys];

    final isAnyFilterActive = _selectedSubject != 'All Subjects' ||
        _selectedStatus != 'All' ||
        _selectedDatePreset != 'All Time';

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          child: Column(
            children: [
              DaydreamTopBar(
                eyebrow: "STUDENT INSIGHTS",
                title: "Student Details",
                actions: [
                  GlassIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: "Refresh database",
                    onTap: () async {
                      await _loadData();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                "Student attendance refreshed from database ✓"),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Header Card (Avatar + Identity)
                              CustomCard(
                                isGlass: true,
                                borderRadius: AppTheme.radiusXl,
                                padding: const EdgeInsets.all(20),
                                child: Row(
                                  children: [
                                    GlassAvatar(
                                      initials: stu.name.isNotEmpty
                                          ? stu.name
                                              .trim()
                                              .split(' ')
                                              .map((e) =>
                                                  e.isNotEmpty ? e[0] : '')
                                              .take(2)
                                              .join()
                                              .toUpperCase()
                                          : 'ST',
                                      size: 60,
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            stu.name.isNotEmpty
                                                ? stu.name
                                                : "Student",
                                            style: AppTheme.headlineMd(context)
                                                .copyWith(
                                                    fontSize: 19,
                                                    fontWeight:
                                                        FontWeight.w500),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            "Roll: ${stu.rollNumber ?? 'N/A'} • ${stu.studentId ?? stu.id}",
                                            style: AppTheme.monoCode(context)
                                                .copyWith(
                                              fontSize: 11.5,
                                              color: AppTheme.getTextSecondary(
                                                  context),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          StatusChip(
                                            label: stu.isActive
                                                ? "Active Student"
                                                : "Inactive",
                                            type: stu.isActive
                                                ? StatusType.present
                                                : StatusType.absent,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              // 2. Prominent Overall Attendance Card
                              CustomCard(
                                isGlass: true,
                                borderRadius: AppTheme.radiusXl,
                                padding: const EdgeInsets.all(20),
                                borderColor: isGoodAttendance
                                    ? AppTheme.presentGreen.withOpacity(0.30)
                                    : AppTheme.absentRed.withOpacity(0.30),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              "OVERALL ATTENDANCE",
                                              style: AppTheme.labelUppercase(
                                                  context),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              "${overallPct.toStringAsFixed(1)}%",
                                              style: AppTheme.displayLg(context)
                                                  .copyWith(
                                                fontSize: 38,
                                                color: isGoodAttendance
                                                    ? AppTheme.presentGreen
                                                    : AppTheme.absentRed,
                                              ),
                                            ),
                                          ],
                                        ),
                                        StatusChip(
                                          label: isGoodAttendance
                                              ? "Good Standing"
                                              : "Defaulter (< 85%)",
                                          type: isGoodAttendance
                                              ? StatusType.present
                                              : StatusType.absent,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusPill),
                                      child: LinearProgressIndicator(
                                        value: totalConducted > 0
                                            ? (presentCount / totalConducted)
                                            : 0.0,
                                        minHeight: 8,
                                        backgroundColor: dark
                                            ? Colors.white10
                                            : AppTheme.primary
                                                .withOpacity(0.14),
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                          isGoodAttendance
                                              ? AppTheme.presentGreen
                                              : AppTheme.absentRed,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12, horizontal: 8),
                                      decoration: BoxDecoration(
                                        color: dark
                                            ? Colors.white.withOpacity(0.05)
                                            : Colors.white.withOpacity(0.55),
                                        borderRadius: BorderRadius.circular(
                                            AppTheme.radiusMd),
                                        border: Border.all(
                                            color: AppTheme.getBorder(context)),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          _StatPill(
                                              label: "PRESENT",
                                              value: "$presentCount",
                                              color: AppTheme.presentGreen),
                                          _StatPill(
                                              label: "ABSENT",
                                              value: "$absentCount",
                                              color: AppTheme.absentRed),
                                          _StatPill(
                                              label: "TOTAL",
                                              value: "$totalConducted",
                                              color: AppTheme.primary),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),

                              // 3. Personal Info & Verification Status Cards
                              CustomCard(
                                isGlass: true,
                                borderRadius: AppTheme.radiusLg,
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "ACADEMIC INFORMATION",
                                      style: AppTheme.labelUppercase(context),
                                    ),
                                    const SizedBox(height: 12),
                                    _InfoRow(
                                        label: "Department",
                                        value: stu.department ??
                                            "Computer Engineering"),
                                    _InfoRow(
                                        label: "Class & Div",
                                        value:
                                            "${stu.year ?? 'SE'} - Division ${stu.division ?? 'A'}"),
                                    if (stu.course?.isNotEmpty == true)
                                      _InfoRow(
                                          label: "Course", value: stu.course!),
                                    if (stu.email.isNotEmpty)
                                      _InfoRow(
                                          label: "Email", value: stu.email),
                                    if (stu.mobile.isNotEmpty)
                                      _InfoRow(
                                          label: "Mobile", value: stu.mobile),
                                    const Divider(height: 18),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        _VerificationBadge(
                                          label: "Face Registration",
                                          isVerified: stu.isFaceRegistered,
                                        ),
                                        _VerificationBadge(
                                          label: "Device Binding",
                                          isVerified: stu.isDeviceBound,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),

                              // 4. Subject-Wise Attendance Breakdown
                              Text(
                                "SUBJECT ATTENDANCE",
                                style: AppTheme.labelUppercase(context),
                              ),
                              const SizedBox(height: 10),

                              if (subjectStats.isEmpty)
                                CustomCard(
                                  isGlass: true,
                                  borderRadius: AppTheme.radiusLg,
                                  padding: const EdgeInsets.all(20),
                                  child: Center(
                                    child: Text(
                                      "No subject sessions recorded yet for ${stu.year}-${stu.division}.",
                                      style: AppTheme.bodySm(context),
                                    ),
                                  ),
                                )
                              else
                                ...subjectStats.map((sub) {
                                  final pct = (sub['pct'] as num).toDouble();
                                  final good = pct >= 85.0;

                                  return Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 10.0),
                                    child: CustomCard(
                                      isGlass: true,
                                      borderRadius: AppTheme.radiusLg,
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  sub['name'] as String,
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600),
                                                ),
                                              ),
                                              Text(
                                                "${pct.toStringAsFixed(0)}%",
                                                style:
                                                    AppTheme.headlineMd(context)
                                                        .copyWith(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w500,
                                                  color: good
                                                      ? AppTheme.presentGreen
                                                      : AppTheme.absentRed,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                                AppTheme.radiusPill),
                                            child: LinearProgressIndicator(
                                              value: (sub['total'] as int) > 0
                                                  ? ((sub['present'] as int) /
                                                      (sub['total'] as int))
                                                  : 0.0,
                                              minHeight: 5,
                                              backgroundColor: dark
                                                  ? Colors.white10
                                                  : AppTheme.primary
                                                      .withOpacity(0.14),
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                good
                                                    ? AppTheme.presentGreen
                                                    : AppTheme.absentRed,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            "Present: ${sub['present']} • Absent: ${sub['absent']} • Total: ${sub['total']}",
                                            style: AppTheme.bodySm(context)
                                                .copyWith(fontSize: 11.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              const SizedBox(height: 22),

                              // 5. Day/Session-Wise Attendance History Section
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "ATTENDANCE HISTORY",
                                    style: AppTheme.labelUppercase(context),
                                  ),
                                  if (isAnyFilterActive)
                                    GlassTextPill(
                                      label: "Clear Filters",
                                      onTap: () {
                                        setState(() {
                                          _selectedSubject = 'All Subjects';
                                          _selectedStatus = 'All';
                                          _selectedDatePreset = 'All Time';
                                          _customDateRange = null;
                                        });
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // Filter Controls (Subject, Status, Date Presets)
                              CustomCard(
                                isGlass: true,
                                borderRadius: AppTheme.radiusLg,
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    // Subject Selector
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: dark
                                            ? Colors.white.withOpacity(0.05)
                                            : Colors.white.withOpacity(0.65),
                                        borderRadius: BorderRadius.circular(
                                            AppTheme.radiusMd),
                                        border: Border.all(
                                            color: AppTheme.getBorder(context)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.book_outlined,
                                              size: 18,
                                              color: AppTheme.primary),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: DropdownButtonHideUnderline(
                                              child: DropdownButton<String>(
                                                dropdownColor: dark
                                                    ? const Color(0xFF1C2638)
                                                    : Colors.white,
                                                value:
                                                    distinctSubjects.contains(
                                                            _selectedSubject)
                                                        ? _selectedSubject
                                                        : 'All Subjects',
                                                isExpanded: true,
                                                icon: const Icon(
                                                    Icons
                                                        .keyboard_arrow_down_rounded,
                                                    color: AppTheme.primary),
                                                items:
                                                    distinctSubjects.map((s) {
                                                  return DropdownMenuItem(
                                                    value: s,
                                                    child: Text(
                                                      s,
                                                      style: AppTheme.bodyMd(
                                                              context)
                                                          .copyWith(
                                                              fontSize: 13.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  );
                                                }).toList(),
                                                onChanged: (val) {
                                                  if (val != null)
                                                    setState(() =>
                                                        _selectedSubject = val);
                                                },
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Status Filter (All, Present, Absent)
                                    Row(
                                      children: [
                                        Text("STATUS:",
                                            style: AppTheme.labelUppercase(
                                                context)),
                                        const SizedBox(width: 8),
                                        for (final st in [
                                          'All',
                                          'Present',
                                          'Absent'
                                        ]) ...[
                                          GestureDetector(
                                            onTap: () => setState(
                                                () => _selectedStatus = st),
                                            child: Container(
                                              margin: const EdgeInsets.only(
                                                  right: 8),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 6),
                                              decoration: BoxDecoration(
                                                color: _selectedStatus == st
                                                    ? (st == 'Present'
                                                        ? AppTheme.presentGreen
                                                        : (st == 'Absent'
                                                            ? AppTheme.absentRed
                                                            : AppTheme.primary))
                                                    : (dark
                                                        ? Colors.white
                                                            .withOpacity(0.06)
                                                        : Colors.white
                                                            .withOpacity(0.55)),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        AppTheme.radiusPill),
                                                border: Border.all(
                                                  color: _selectedStatus == st
                                                      ? Colors.transparent
                                                      : AppTheme.getBorder(
                                                          context),
                                                ),
                                              ),
                                              child: Text(
                                                st,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: _selectedStatus == st
                                                      ? Colors.white
                                                      : AppTheme
                                                          .getTextSecondary(
                                                              context),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 10),

                                    // Date Presets
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          for (final preset in [
                                            'All Time',
                                            'This Month',
                                            'Last Month',
                                            'This Week',
                                            'Today',
                                            'Custom'
                                          ]) ...[
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  right: 6.0),
                                              child: ChoiceChip(
                                                label: Text(preset,
                                                    style: const TextStyle(
                                                        fontSize: 11.5)),
                                                selected: _selectedDatePreset ==
                                                    preset,
                                                onSelected: (sel) async {
                                                  if (!sel) return;
                                                  if (preset == 'Custom') {
                                                    final picked =
                                                        await showDateRangePicker(
                                                      context: context,
                                                      firstDate: DateTime(2025),
                                                      lastDate: DateTime(2027),
                                                      initialDateRange:
                                                          _customDateRange ??
                                                              DateTimeRange(
                                                                start: now.subtract(
                                                                    const Duration(
                                                                        days:
                                                                            30)),
                                                                end: now,
                                                              ),
                                                    );
                                                    if (picked != null) {
                                                      setState(() {
                                                        _selectedDatePreset =
                                                            'Custom';
                                                        _customDateRange =
                                                            picked;
                                                      });
                                                    }
                                                  } else {
                                                    setState(() {
                                                      _selectedDatePreset =
                                                          preset;
                                                      _customDateRange = null;
                                                    });
                                                  }
                                                },
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              // History List of Sessions
                              if (filteredSessions.isEmpty)
                                CustomCard(
                                  isGlass: true,
                                  borderRadius: AppTheme.radiusLg,
                                  padding: const EdgeInsets.all(24),
                                  child: Center(
                                    child: Column(
                                      children: [
                                        CategoryGradientCircle(
                                          icon: Icons.event_busy_outlined,
                                          colors: [
                                            AppTheme.primary,
                                            AppTheme.aiPurple
                                          ],
                                          size: 50,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          "No attendance records found for the selected filters.",
                                          textAlign: TextAlign.center,
                                          style: AppTheme.bodySm(context),
                                        ),
                                        if (isAnyFilterActive) ...[
                                          const SizedBox(height: 12),
                                          GlassTextPill(
                                            label: "Clear Filters",
                                            onTap: () {
                                              setState(() {
                                                _selectedSubject =
                                                    'All Subjects';
                                                _selectedStatus = 'All';
                                                _selectedDatePreset =
                                                    'All Time';
                                                _customDateRange = null;
                                              });
                                            },
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                )
                              else
                                ...filteredSessions.map((sess) {
                                  final isPresent = recordBySessId
                                          .containsKey(sess.sessionId) &&
                                      recordBySessId[sess.sessionId]!
                                              .status
                                              .toLowerCase() ==
                                          'present';
                                  final subName = _resolveSubjectName(
                                      sess.subject, sess.subjectId);
                                  final dateStr = DateFormat('dd MMM yyyy')
                                      .format(sess.startTime);
                                  final isProcessing = _processingSessionIds
                                      .contains(sess.sessionId);
                                  final isAuthorized =
                                      _isFacultyAuthorizedForSession(sess);

                                  return Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 10.0),
                                    child: CustomCard(
                                      isGlass: true,
                                      borderRadius: AppTheme.radiusLg,
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                dateStr.toUpperCase(),
                                                style: AppTheme.labelUppercase(
                                                    context),
                                              ),
                                              StatusChip(
                                                label: isPresent
                                                    ? "Present"
                                                    : "Absent",
                                                type: isPresent
                                                    ? StatusType.present
                                                    : StatusType.absent,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            subName,
                                            style: AppTheme.bodyMd(context)
                                                .copyWith(
                                                    fontWeight:
                                                        FontWeight.w600),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            "${sess.sessionId} • ${sess.timeSlot}${sess.room.isNotEmpty ? ' • ${sess.room}' : ''}",
                                            style: AppTheme.bodySm(context)
                                                .copyWith(fontSize: 12),
                                          ),
                                          const SizedBox(height: 12),

                                          // Manual Action Button
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              if (!isAuthorized)
                                                Text(
                                                  "Unauthorized to edit",
                                                  style: AppTheme.captionStyle(
                                                          context)
                                                      .copyWith(
                                                          fontStyle:
                                                              FontStyle.italic),
                                                )
                                              else if (isProcessing)
                                                const SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child:
                                                      CircularProgressIndicator(
                                                          strokeWidth: 2),
                                                )
                                              else if (isPresent)
                                                OutlinedButton.icon(
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                    foregroundColor:
                                                        AppTheme.absentRed,
                                                    side: BorderSide(
                                                        color: AppTheme
                                                            .absentRed
                                                            .withOpacity(0.6)),
                                                    shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius
                                                            .circular(AppTheme
                                                                .radiusPill)),
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 14,
                                                        vertical: 8),
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                  ),
                                                  icon: const Icon(
                                                      Icons
                                                          .remove_circle_outline_rounded,
                                                      size: 16),
                                                  label: const Text(
                                                      "Unmark Attendance",
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700)),
                                                  onPressed: () =>
                                                      _confirmAndUnmarkAttendance(
                                                          sess),
                                                )
                                              else
                                                ElevatedButton.icon(
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        AppTheme.presentGreen,
                                                    foregroundColor:
                                                        Colors.white,
                                                    elevation: 0,
                                                    shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius
                                                            .circular(AppTheme
                                                                .radiusPill)),
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 14,
                                                        vertical: 8),
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                  ),
                                                  icon: const Icon(
                                                      Icons
                                                          .check_circle_outline_rounded,
                                                      size: 16),
                                                  label: const Text(
                                                      "Mark Attendance",
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w700)),
                                                  onPressed: () =>
                                                      _confirmAndMarkAttendance(
                                                          sess),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatPill(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: AppTheme.displayMd(context).copyWith(
              fontSize: 22, fontWeight: FontWeight.w300, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTheme.labelUppercase(context),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: AppTheme.bodySm(context).copyWith(fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTheme.bodyMd(context).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  final String label;
  final bool isVerified;

  const _VerificationBadge({required this.label, required this.isVerified});

  @override
  Widget build(BuildContext context) {
    final color = isVerified ? AppTheme.presentGreen : const Color(0xFFF59E0B);

    return Row(
      children: [
        Icon(isVerified ? Icons.check_circle_rounded : Icons.pending_rounded,
            size: 16, color: color),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 11, color: AppTheme.getTextSecondary(context))),
            Text(
              isVerified ? "✓ Registered" : "Pending",
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ],
    );
  }
}
