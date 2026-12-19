import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../models/session_model.dart';
import '../../models/attendance_record.dart';
import '../../models/user_model.dart';
import '../../providers/attendance_provider.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';
import '../../widgets/status_chip.dart';

class FacultyLiveSessionScreen extends StatefulWidget {
  final AttendanceSessionModel? session;
  final bool isActiveTab;

  const FacultyLiveSessionScreen({
    super.key,
    this.session,
    this.isActiveTab = true,
  });

  @override
  State<FacultyLiveSessionScreen> createState() =>
      _FacultyLiveSessionScreenState();
}

class _FacultyLiveSessionScreenState extends State<FacultyLiveSessionScreen> {
  String? _activeSessionId;
  String? _loadedForSessionId;
  List<AttendanceRecordModel> _liveRecords = [];
  List<UserModel> _enrolledStudents = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _activeSessionId = widget.session?.sessionId;
    MongoDbService.dbChangeVersion.addListener(_onDbChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void didUpdateWidget(covariant FacultyLiveSessionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActiveTab && !oldWidget.isActiveTab) {
      _loadData(silent: _enrolledStudents.isNotEmpty);
    }
  }

  void _onDbChanged() {
    if (!mounted) return;
    if (widget.isActiveTab) {
      _loadData(silent: _enrolledStudents.isNotEmpty);
    }
  }

  @override
  void dispose() {
    MongoDbService.dbChangeVersion.removeListener(_onDbChanged);
    super.dispose();
  }

  List<AttendanceSessionModel> _dedupeSessions(
      List<AttendanceSessionModel> sessions) {
    final seen = <String>{};
    final result = <AttendanceSessionModel>[];
    for (final s in sessions) {
      if (s.sessionId.isNotEmpty && seen.add(s.sessionId)) {
        result.add(s);
      }
    }
    return result;
  }

  AttendanceSessionModel? _resolveActiveSession(
      List<AttendanceSessionModel> uniqueSessions) {
    if (uniqueSessions.isEmpty) return widget.session;
    if (_activeSessionId != null) {
      for (final s in uniqueSessions) {
        if (s.sessionId == _activeSessionId) return s;
      }
    }
    if (widget.session != null) {
      for (final s in uniqueSessions) {
        if (s.sessionId == widget.session!.sessionId) return s;
      }
    }
    return uniqueSessions.firstWhere(
      (s) => s.calculatedStatus == SessionStatus.active,
      orElse: () => uniqueSessions.first,
    );
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent || _enrolledStudents.isEmpty) {
      setState(() => _isLoading = true);
    }

    final att = Provider.of<AttendanceProvider>(context, listen: false);
    final uniqueSessions = _dedupeSessions(att.sessions);
    final sess = _resolveActiveSession(uniqueSessions);

    if (sess != null && _loadedForSessionId != sess.sessionId && !_isLoading) {
      _loadedForSessionId = sess.sessionId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadData(silent: true);
      });
    }
    if (sess != null) {
      _activeSessionId = sess.sessionId;
      _loadedForSessionId = sess.sessionId;
    }

    if (sess != null) {
      final futures = await Future.wait([
        MongoDbService.getRecordsBySessionId(sess.sessionId),
        MongoDbService.getStudentsByClass(
          year: sess.year.isNotEmpty ? sess.year : null,
          division: sess.division.isNotEmpty ? sess.division : null,
          department: sess.branch.isNotEmpty ? sess.branch : null,
        ),
      ]);

      final records = futures[0] as List<AttendanceRecordModel>;
      final students = futures[1] as List<UserModel>;

      if (mounted) {
        setState(() {
          _liveRecords = records;
          _enrolledStudents = students;
          _isLoading = false;
        });
      }
    } else {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showStudentDetail(UserModel student, AttendanceRecordModel? record) {
    final dark = AppTheme.isDark(context);
    final isPresent =
        record != null && record.status.toLowerCase() == 'present';
    final rollStr = student.rollNumber ?? '';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.getSurface(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color:
                dark ? Colors.white.withOpacity(0.12) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: isPresent
                      ? AppTheme.presentBg
                      : AppTheme.surfaceContainer,
                  child: Text(
                    rollStr.isNotEmpty ? rollStr : 'STU',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: isPresent
                          ? AppTheme.presentGreen
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name.isNotEmpty
                            ? student.name
                            : "Student $rollStr",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "Roll: ${rollStr.isNotEmpty ? rollStr : 'N/A'} • ${student.year ?? 'SE'} Div ${student.division ?? 'A'}",
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.getTextSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  label: isPresent ? "Present" : "Not Marked",
                  type: isPresent ? StatusType.present : StatusType.expired,
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            Text(
              "Verification Diagnostics",
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 12),
            _DiagnosticRow(
              icon: Icons.access_time_rounded,
              label: "Verification Time",
              value: record != null
                  ? DateFormat('hh:mm a').format(record.timestamp)
                  : "Not marked",
            ),
            _DiagnosticRow(
              icon: Icons.face_retouching_natural_rounded,
              label: "Face Verification Confidence",
              value: record != null
                  ? "${(record.faceConfidence > 1.0 ? record.faceConfidence : record.faceConfidence * 100).toStringAsFixed(1)}%"
                  : "Pending face match",
              isSuccess: record != null && record.faceConfidence > 0.6,
            ),
            _DiagnosticRow(
              icon: Icons.location_on_rounded,
              label: "Location Verification",
              value: record != null
                  ? (record.locationVerified
                      ? "Location Verified ✓ (${record.distanceMeters.toStringAsFixed(0)} m)"
                      : "Outside Radius (${record.distanceMeters.toStringAsFixed(0)} m)")
                  : "Pending GPS",
              isSuccess: record != null && record.locationVerified,
            ),
            _DiagnosticRow(
              icon: Icons.phonelink_lock_rounded,
              label: "Device Verification",
              value: record != null
                  ? (record.deviceVerified
                      ? "Device Verified ✓"
                      : "Device Verification Failed")
                  : "Pending check",
              isSuccess: record != null && record.deviceVerified,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final att = Provider.of<AttendanceProvider>(context);
    final dark = AppTheme.isDark(context);
    final uniqueSessions = _dedupeSessions(att.sessions);
    final sess = _resolveActiveSession(uniqueSessions);

    if (sess != null && _loadedForSessionId != sess.sessionId && !_isLoading) {
      _loadedForSessionId = sess.sessionId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadData(silent: true);
      });
    }

    // Build joined student roster with real records
    final recordMap = <String, AttendanceRecordModel>{};
    for (final r in _liveRecords) {
      if (r.rollNumber.isNotEmpty) recordMap[r.rollNumber] = r;
      if (r.studentId.isNotEmpty) recordMap[r.studentId] = r;
    }

    // List of student rows
    final List<Map<String, dynamic>> roster = [];
    if (_enrolledStudents.isNotEmpty) {
      for (final st in _enrolledStudents) {
        final rollKey = st.rollNumber ?? '';
        final stuIdKey = st.studentId ?? st.id;
        final rec = (rollKey.isNotEmpty ? recordMap[rollKey] : null) ??
            recordMap[stuIdKey] ??
            recordMap[st.id];
        roster.add({
          'student': st,
          'record': rec,
          'isPresent': rec != null && rec.status.toLowerCase() == 'present',
        });
      }
    } else {
      // Fallback to records if no enrolled student records found
      for (final rec in _liveRecords) {
        final dummyStu = UserModel(
          id: rec.studentId,
          name: rec.studentName.isNotEmpty
              ? rec.studentName
              : "Student ${rec.rollNumber}",
          email: '',
          mobile: '',
          role: UserRole.student,
          rollNumber: rec.rollNumber,
          studentId: rec.studentId,
        );
        roster.add({
          'student': dummyStu,
          'record': rec,
          'isPresent': rec.status.toLowerCase() == 'present',
        });
      }
    }

    final presentCount = roster.where((r) => r['isPresent'] == true).length;
    final totalCount = roster.length;
    final notMarkedCount =
        totalCount > presentCount ? totalCount - presentCount : 0;

    // Filter by search query
    final filteredRoster = roster.where((item) {
      if (_searchQuery.isEmpty) return true;
      final st = item['student'] as UserModel;
      final query = _searchQuery.toLowerCase();
      final roll = st.rollNumber ?? '';
      return st.name.toLowerCase().contains(query) ||
          roll.toLowerCase().contains(query);
    }).toList();

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              DaydreamTopBar(
                eyebrow: "REAL-TIME ROSTER",
                title: "Live Session Monitor",
                showBack: widget.session != null || Navigator.canPop(context),
                actions: [
                  GlassIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: "Refresh from database",
                    onTap: () async {
                      await _loadData();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                "Live attendance refreshed from database ✓"),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadData,
                  child: Column(
                    children: [
                      // Session Switcher / Dropdown if multiple sessions exist
                      if (uniqueSessions.length > 1 && sess != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
                          child: CustomCard(
                            isGlass: true,
                            borderRadius: AppTheme.radiusMd,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 2),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                dropdownColor: dark
                                    ? const Color(0xFF1C2638)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                                menuMaxHeight: 280,
                                value: sess.sessionId,
                                isExpanded: true,
                                icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: AppTheme.primary),
                                items: uniqueSessions.map((s) {
                                  final st = s.calculatedStatus;
                                  final statusTag = st == SessionStatus.active
                                      ? "ACTIVE"
                                      : (st == SessionStatus.upcoming
                                          ? "UPCOMING"
                                          : "EXPIRED");
                                  return DropdownMenuItem<String>(
                                    value: s.sessionId,
                                    child: Text(
                                      "${s.subject} • ${s.year}-${s.division} ($statusTag)",
                                      style: AppTheme.bodyMd(context).copyWith(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
                                onChanged: (newSessionId) {
                                  if (newSessionId != null) {
                                    setState(() {
                                      _activeSessionId = newSessionId;
                                    });
                                    _loadData();
                                  }
                                },
                              ),
                            ),
                          ),
                        ),

                      // Session Summary Glass Card
                      Padding(
                        padding:
                            const EdgeInsets.fromLTRB(20.0, 6.0, 20.0, 6.0),
                        child: CustomCard(
                          isGlass: true,
                          borderRadius: AppTheme.radiusXl,
                          padding: const EdgeInsets.all(18),
                          child: sess == null
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Text(
                                      "No attendance sessions found in database.\nUse 'Create Session' to publish a new session.",
                                      textAlign: TextAlign.center,
                                      style: AppTheme.bodySm(context),
                                    ),
                                  ),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "${sess.year.isNotEmpty ? sess.year : 'SE'} ${sess.branch.isNotEmpty ? sess.branch : 'Computer'} • DIV ${sess.division.isNotEmpty ? sess.division : 'A'}",
                                                style: AppTheme.labelUppercase(
                                                    context,
                                                    color: AppTheme.primary),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                sess.subject.isNotEmpty
                                                    ? sess.subject
                                                    : 'Teaching Session',
                                                style:
                                                    AppTheme.headlineMd(context)
                                                        .copyWith(
                                                            fontSize: 19,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w500),
                                              ),
                                            ],
                                          ),
                                        ),
                                        StatusChip(
                                          label: sess.calculatedStatus ==
                                                  SessionStatus.active
                                              ? "Active"
                                              : (sess.calculatedStatus ==
                                                      SessionStatus.upcoming
                                                  ? "Upcoming"
                                                  : "Expired"),
                                          type: sess.calculatedStatus ==
                                                  SessionStatus.active
                                              ? StatusType.active
                                              : (sess.calculatedStatus ==
                                                      SessionStatus.upcoming
                                                  ? StatusType.upcoming
                                                  : StatusType.expired),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        const Icon(Icons.meeting_room_outlined,
                                            size: 14, color: AppTheme.primary),
                                        const SizedBox(width: 4),
                                        Text(
                                          sess.room.isNotEmpty
                                              ? sess.room
                                              : 'Classroom',
                                          style: AppTheme.bodySm(context)
                                              .copyWith(fontSize: 12),
                                        ),
                                        const SizedBox(width: 12),
                                        const Icon(Icons.schedule_outlined,
                                            size: 14, color: AppTheme.primary),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            sess.timeSlot,
                                            style: AppTheme.labelMd(context)
                                                .copyWith(
                                              fontSize: 12,
                                              color: AppTheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          "${sess.allowedRadiusMeters.toInt()}m GPS",
                                          style: AppTheme.bodySm(context)
                                              .copyWith(fontSize: 11.5),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    // Counters: Present, Not Marked, Total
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
                                          _LiveCounter(
                                            label: "PRESENT",
                                            count: "$presentCount",
                                            color: AppTheme.presentGreen,
                                          ),
                                          _LiveCounter(
                                            label: "NOT MARKED",
                                            count: "$notMarkedCount",
                                            color: AppTheme.warningOrange,
                                          ),
                                          _LiveCounter(
                                            label: "TOTAL CLASS",
                                            count: "$totalCount",
                                            color: AppTheme.primary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),

                      // Roster Header & Search
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                        child: Row(
                          children: [
                            Text(
                              "STUDENT ROSTER",
                              style: AppTheme.labelUppercase(context),
                            ),
                            const Spacer(),
                            SizedBox(
                              width: 175,
                              height: 40,
                              child: TextField(
                                style: AppTheme.bodyMd(context)
                                    .copyWith(fontSize: 13),
                                decoration: InputDecoration(
                                  hintText: "Search roll / name",
                                  hintStyle: AppTheme.bodySm(context)
                                      .copyWith(fontSize: 12),
                                  prefixIcon: const Icon(Icons.search_rounded,
                                      size: 18, color: AppTheme.primary),
                                  contentPadding: const EdgeInsets.symmetric(
                                      vertical: 0, horizontal: 10),
                                  filled: true,
                                  fillColor: dark
                                      ? Colors.white.withOpacity(0.06)
                                      : Colors.white.withOpacity(0.70),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusPill),
                                    borderSide: BorderSide(
                                        color: AppTheme.getBorder(context)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusPill),
                                    borderSide: BorderSide(
                                        color: AppTheme.getBorder(context)),
                                  ),
                                ),
                                onChanged: (val) {
                                  setState(() {
                                    _searchQuery = val.trim();
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Live Student Roster List
                      Expanded(
                        child: _isLoading
                            ? const DaydreamPulseLoader(
                                message: "Loading live session roster...",
                              )
                            : filteredRoster.isEmpty
                                ? LayoutBuilder(
                                    builder: (ctx, constraints) {
                                      return SingleChildScrollView(
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(
                                              minHeight: constraints.maxHeight),
                                          child: Center(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 24.0,
                                                      vertical: 8.0),
                                              child: CustomCard(
                                                isGlass: true,
                                                borderRadius: AppTheme.radiusXl,
                                                padding:
                                                    const EdgeInsets.all(24),
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    CategoryGradientCircle(
                                                      icon: Icons
                                                          .people_outline_rounded,
                                                      colors: [
                                                        AppTheme.primary,
                                                        AppTheme.aiPurple
                                                      ],
                                                      size: 52,
                                                    ),
                                                    const SizedBox(height: 12),
                                                    Text(
                                                      "No Attendance Records Found",
                                                      style: AppTheme
                                                              .headlineMd(
                                                                  context)
                                                          .copyWith(
                                                              fontSize: 16,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      "When students verify attendance, records appear here automatically.",
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: AppTheme.bodySm(
                                                          context),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  )
                                : ListView.builder(
                                    padding: EdgeInsets.fromLTRB(
                                      20,
                                      0,
                                      20,
                                      widget.session == null ? 124 : MediaQuery.of(context).padding.bottom + 24,
                                    ),
                                    itemCount: filteredRoster.length,
                                    itemBuilder: (ctx, idx) {
                                      final item = filteredRoster[idx];
                                      final st = item['student'] as UserModel;
                                      final rec = item['record']
                                          as AttendanceRecordModel?;
                                      final isPresent =
                                          item['isPresent'] == true;
                                      final timeStr = rec != null
                                          ? DateFormat('hh:mm a')
                                              .format(rec.timestamp)
                                          : "-";
                                      final roll = st.rollNumber ?? '';

                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 10.0),
                                        child: CustomCard(
                                          isGlass: true,
                                          borderRadius: AppTheme.radiusLg,
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 14),
                                          onTap: () =>
                                              _showStudentDetail(st, rec),
                                          child: Row(
                                            children: [
                                              GlassAvatar(
                                                initials: roll.isNotEmpty
                                                    ? roll
                                                    : 'STU',
                                                size: 44,
                                                textColor: isPresent
                                                    ? AppTheme.presentGreen
                                                    : AppTheme.getTextSecondary(
                                                        context),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      st.name.isNotEmpty
                                                          ? st.name
                                                          : "Student $roll",
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: AppTheme.bodyMd(
                                                              context)
                                                          .copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600),
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Row(
                                                      children: [
                                                        Text(
                                                          "Time: $timeStr",
                                                          style:
                                                              AppTheme.bodySm(
                                                                      context)
                                                                  .copyWith(
                                                                      fontSize:
                                                                          11.5),
                                                        ),
                                                        if (rec != null &&
                                                            rec.locationVerified) ...[
                                                          const SizedBox(
                                                              width: 8),
                                                          const Text(
                                                            "• GPS ✓",
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              color: AppTheme
                                                                  .presentGreen,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          ),
                                                        ],
                                                        if (rec != null &&
                                                            rec.deviceVerified) ...[
                                                          const SizedBox(
                                                              width: 6),
                                                          const Text(
                                                            "• Device ✓",
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              color: AppTheme
                                                                  .primary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              StatusChip(
                                                label: isPresent
                                                    ? "Present"
                                                    : "Not Marked",
                                                type: isPresent
                                                    ? StatusType.present
                                                    : StatusType.expired,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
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

class _LiveCounter extends StatelessWidget {
  final String label;
  final String count;
  final Color color;

  const _LiveCounter(
      {required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count,
          style: AppTheme.displayMd(context).copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w300,
            color: color,
          ),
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

class _DiagnosticRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool? isSuccess;

  const _DiagnosticRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isSuccess,
  });

  @override
  Widget build(BuildContext context) {
    Color? valColor;
    if (isSuccess != null) {
      valColor = isSuccess! ? AppTheme.presentGreen : AppTheme.absentRed;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.getTextSecondary(context),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valColor ?? AppTheme.getTextPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
