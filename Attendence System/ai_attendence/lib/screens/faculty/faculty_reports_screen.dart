import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../models/session_model.dart';
import '../../models/user_model.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';
import '../../widgets/status_chip.dart';

class FacultyReportsScreen extends StatefulWidget {
  const FacultyReportsScreen({super.key});

  @override
  State<FacultyReportsScreen> createState() => _FacultyReportsScreenState();
}

class _FacultyReportsScreenState extends State<FacultyReportsScreen> {
  String _selectedDepartment = "All";
  String _selectedYear = "All";
  String _selectedDivision = "All";
  String _selectedSubject = "All Subjects";

  List<String> _subjects = ["All Subjects"];
  List<String> _departments = [
    "All",
    ...AppConfig.departments,
  ];
  final List<String> _years = ["All", "FE", "SE", "TE", "BE"];
  final List<String> _divisions = ["All", "A", "B", "C", "D"];

  Map<String, String> _subjectMap = {};
  bool _isLoading = true;
  bool _showDefaultersOnly = false;
  List<Map<String, dynamic>> _reportsData = [];
  int _totalConductedSessions = 0;

  @override
  void initState() {
    super.initState();
    MongoDbService.dbChangeVersion.addListener(_onDbChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void dispose() {
    MongoDbService.dbChangeVersion.removeListener(_onDbChanged);
    super.dispose();
  }

  void _onDbChanged() {
    if (mounted) {
      _loadData();
    }
  }

  String _resolveSubjectName(String subject, String subjectId) {
    final k1 = subject.trim();
    final k2 = subjectId.trim();
    return _subjectMap[k1] ??
        _subjectMap[k1.toLowerCase()] ??
        _subjectMap[k1.toUpperCase()] ??
        _subjectMap[k2] ??
        _subjectMap[k2.toLowerCase()] ??
        _subjectMap[k2.toUpperCase()] ??
        (k1.isNotEmpty ? k1 : k2);
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final att = Provider.of<AttendanceProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser;

    // Fetch all subjects directly from MongoDB subjects collection
    final subMap = await MongoDbService.getSubjectMap(forceRefresh: true);
    _subjectMap = subMap;

    final allSubjectNames = await MongoDbService.getAllSubjectNames();
    final subList = allSubjectNames
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final deptSet = <String>{
      "All",
      ...AppConfig.departments,
    };
    if (user?.department != null && user!.department!.trim().isNotEmpty) {
      deptSet.add(
        AttendanceSessionModel.normalizeDepartment(
          user.department!.trim(),
          AppConfig.departments,
        ),
      );
    }
    for (final s in att.sessions) {
      if (s.branch.trim().isNotEmpty) {
        deptSet.add(
          AttendanceSessionModel.normalizeDepartment(
            s.branch.trim(),
            AppConfig.departments,
          ),
        );
      }
    }

    _departments = deptSet.toList();
    _subjects = ["All Subjects", ...subList];
    if (!_subjects.contains(_selectedSubject)) {
      _selectedSubject = "All Subjects";
    }
    if (!_departments.contains(_selectedDepartment)) {
      _selectedDepartment = "All";
    }

    await _generateReport();
  }

  Future<void> _generateReport() async {
    setState(() => _isLoading = true);
    final att = Provider.of<AttendanceProvider>(context, listen: false);
    final now = DateTime.now();

    // 1. Filter conducted sessions for selected subject, department, year, and division
    final matchingSessions = att.sessions.where((s) {
      final isConducted = s.endTime.isBefore(now) ||
          s.calculatedStatus == SessionStatus.expired ||
          s.calculatedStatus == SessionStatus.closed;
      if (!isConducted) return false;

      if (_selectedSubject != "All Subjects") {
        final resolved =
            _resolveSubjectName(s.subject, s.subjectId).toLowerCase();
        if (resolved != _selectedSubject.toLowerCase() &&
            s.subject.toLowerCase() != _selectedSubject.toLowerCase()) {
          return false;
        }
      }

      if (_selectedDepartment != "All" &&
          !AttendanceSessionModel.departmentsMatch(
              s.branch, _selectedDepartment)) {
        return false;
      }

      if (_selectedYear != "All" &&
          !AttendanceSessionModel.yearsMatch(s.year, _selectedYear)) {
        return false;
      }

      if (_selectedDivision != "All" &&
          s.division.trim().toLowerCase() !=
              _selectedDivision.trim().toLowerCase()) {
        return false;
      }

      return true;
    }).toList();

    _totalConductedSessions = matchingSessions.length;

    // 2. Load enrolled students strictly matching the selected department, year, and division
    final List<UserModel> students = await MongoDbService.getStudentsByClass(
      year: _selectedYear != "All" ? _selectedYear : null,
      division: _selectedDivision != "All" ? _selectedDivision : null,
      department: _selectedDepartment != "All" ? _selectedDepartment : null,
    );

    // 3. Batch fetch records for matching sessions from MongoDB
    final sessionIds = matchingSessions.map((s) => s.sessionId).toList();
    final allRecords = await MongoDbService.getRecordsForSessions(sessionIds);

    // Map: student identifier -> Set of present sessionIds (prevents duplicate counting)
    final presentSessionsByStudentKey = <String, Set<String>>{};
    for (final rec in allRecords) {
      if (rec.status.toLowerCase() == 'present' && rec.sessionId.isNotEmpty) {
        final key1 = rec.rollNumber.trim().toLowerCase();
        final key2 = rec.studentId.trim().toLowerCase();
        if (key1.isNotEmpty) {
          presentSessionsByStudentKey
              .putIfAbsent(key1, () => <String>{})
              .add(rec.sessionId);
        }
        if (key2.isNotEmpty) {
          presentSessionsByStudentKey
              .putIfAbsent(key2, () => <String>{})
              .add(rec.sessionId);
        }
      }
    }

    // 4. Calculate Attendance for each student based on sessions applicable to their class
    final List<Map<String, dynamic>> computed = [];

    for (final st in students) {
      final roll = st.rollNumber ?? '';
      final rollKey = roll.trim().toLowerCase();
      final idKey = (st.studentId ?? st.id).trim().toLowerCase();

      final applicableSessions = matchingSessions.where((s) {
        return s.isEligibleForStudent(
          studentYear: st.year,
          studentBranch: st.department ?? st.course,
          studentDivision: st.division,
        );
      }).toList();

      final applicableSessionIds =
          applicableSessions.map((s) => s.sessionId).toSet();
      final studentPresentIds = <String>{};
      if (rollKey.isNotEmpty &&
          presentSessionsByStudentKey.containsKey(rollKey)) {
        studentPresentIds.addAll(
          presentSessionsByStudentKey[rollKey]!
              .where(applicableSessionIds.contains),
        );
      }
      if (idKey.isNotEmpty && presentSessionsByStudentKey.containsKey(idKey)) {
        studentPresentIds.addAll(
          presentSessionsByStudentKey[idKey]!
              .where(applicableSessionIds.contains),
        );
      }

      final total = applicableSessions.length;
      final present = studentPresentIds.length;
      final absent = total > present ? total - present : 0;
      final pct = total > 0 ? (present / total) * 100.0 : 0.0;
      final isDefaulter = total > 0 && pct < 85.0;

      computed.add({
        'roll': roll.isNotEmpty ? roll : 'STU',
        'name': st.name.isNotEmpty ? st.name : "Student $roll",
        'class': "${st.year ?? ''} - Div ${st.division ?? ''}".trim(),
        'present': present,
        'absent': absent,
        'total': total,
        'pct': pct,
        'isDefaulter': isDefaulter,
      });
    }

    // Sort by roll number (numeric first, then lexicographic)
    computed.sort((a, b) {
      final rA = a['roll'] as String;
      final rB = b['roll'] as String;
      final nA = int.tryParse(rA);
      final nB = int.tryParse(rB);
      if (nA != null && nB != null) return nA.compareTo(nB);
      return rA.compareTo(rB);
    });

    if (mounted) {
      setState(() {
        _reportsData = computed;
        _isLoading = false;
      });
    }
  }

  void _resetFilters() {
    setState(() {
      _selectedSubject = "All Subjects";
      _selectedDepartment = "All";
      _selectedYear = "All";
      _selectedDivision = "All";
      _showDefaultersOnly = false;
    });
    _generateReport();
  }

  void _onExportReport(String format) {
    if (_reportsData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              "No report data available to export for the selected filters."),
          backgroundColor: AppTheme.warningOrange,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "Exporting ${_selectedSubject != 'All Subjects' ? _selectedSubject : 'Attendance'} report (${_reportsData.length} students) as $format ✓",
        ),
        backgroundColor: AppTheme.primaryBlue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    // Apply Defaulter filter
    final displayedData = _showDefaultersOnly
        ? _reportsData.where((item) => item['isDefaulter'] == true).toList()
        : _reportsData;

    final defaultersCount =
        _reportsData.where((item) => item['isDefaulter'] == true).length;
    final hasActiveFilters = _selectedSubject != "All Subjects" ||
        _selectedDepartment != "All" ||
        _selectedYear != "All" ||
        _selectedDivision != "All";

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          child: Column(
            children: [
              DaydreamTopBar(
                eyebrow: "ANALYTICS & SUMMARIES",
                title: "Attendance Reports",
                actions: [
                  GlassIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: "Refresh report",
                    onTap: _loadData,
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    tooltip: "Export report",
                    color: dark ? const Color(0xFF1C2638) : Colors.white,
                    onSelected: _onExportReport,
                    itemBuilder: (ctx) => const [
                      PopupMenuItem(value: 'CSV', child: Text("Export as CSV")),
                      PopupMenuItem(value: 'PDF', child: Text("Export as PDF")),
                    ],
                    child: IgnorePointer(
                      child: GlassIconButton(
                        icon: Icons.download_rounded,
                        onTap: () {},
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadData,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Filter Controls Glass Card
                        CustomCard(
                          isGlass: true,
                          borderRadius: AppTheme.radiusLg,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              // Subject Dropdown
                              DropdownButtonFormField<String>(
                                value: _subjects.contains(_selectedSubject)
                                    ? _selectedSubject
                                    : _subjects.first,
                                isExpanded: true,
                                style: AppTheme.bodyMd(context)
                                    .copyWith(fontSize: 13.5),
                                dropdownColor: dark
                                    ? const Color(0xFF1C2638)
                                    : Colors.white,
                                decoration: InputDecoration(
                                  labelText: "Subject",
                                  prefixIcon: const Icon(
                                      Icons.menu_book_outlined,
                                      size: 18,
                                      color: AppTheme.primary),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  filled: true,
                                  fillColor: dark
                                      ? Colors.white.withOpacity(0.05)
                                      : Colors.white.withOpacity(0.65),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusMd),
                                    borderSide: BorderSide(
                                        color: AppTheme.getBorder(context)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusMd),
                                    borderSide: BorderSide(
                                        color: AppTheme.getBorder(context)),
                                  ),
                                ),
                                items: _subjects
                                    .map((s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(
                                            s,
                                            style: AppTheme.bodyMd(context)
                                                .copyWith(
                                                    fontSize: 13.5,
                                                    fontWeight:
                                                        FontWeight.w500),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _selectedSubject = v);
                                    _generateReport();
                                  }
                                },
                              ),
                              const SizedBox(height: 10),

                              // Department Dropdown
                              DropdownButtonFormField<String>(
                                value:
                                    _departments.contains(_selectedDepartment)
                                        ? _selectedDepartment
                                        : _departments.first,
                                isExpanded: true,
                                style: AppTheme.bodyMd(context)
                                    .copyWith(fontSize: 13.5),
                                dropdownColor: dark
                                    ? const Color(0xFF1C2638)
                                    : Colors.white,
                                decoration: InputDecoration(
                                  labelText: "Department",
                                  prefixIcon: const Icon(
                                      Icons.apartment_outlined,
                                      size: 18,
                                      color: AppTheme.primary),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  filled: true,
                                  fillColor: dark
                                      ? Colors.white.withOpacity(0.05)
                                      : Colors.white.withOpacity(0.65),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusMd),
                                    borderSide: BorderSide(
                                        color: AppTheme.getBorder(context)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        AppTheme.radiusMd),
                                    borderSide: BorderSide(
                                        color: AppTheme.getBorder(context)),
                                  ),
                                ),
                                items: _departments
                                    .map((d) => DropdownMenuItem(
                                          value: d,
                                          child: Text(
                                            d == "All" ? "All Departments" : d,
                                            style: AppTheme.bodyMd(context)
                                                .copyWith(fontSize: 13.5),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _selectedDepartment = v);
                                    _generateReport();
                                  }
                                },
                              ),
                              const SizedBox(height: 10),

                              // Year & Division Row
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: _selectedYear,
                                      isExpanded: true,
                                      style: AppTheme.bodyMd(context)
                                          .copyWith(fontSize: 13.5),
                                      dropdownColor: dark
                                          ? const Color(0xFF1C2638)
                                          : Colors.white,
                                      decoration: InputDecoration(
                                        labelText: "Year",
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 10),
                                        filled: true,
                                        fillColor: dark
                                            ? Colors.white.withOpacity(0.05)
                                            : Colors.white.withOpacity(0.65),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppTheme.radiusMd),
                                          borderSide: BorderSide(
                                              color:
                                                  AppTheme.getBorder(context)),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppTheme.radiusMd),
                                          borderSide: BorderSide(
                                              color:
                                                  AppTheme.getBorder(context)),
                                        ),
                                      ),
                                      items: _years
                                          .map((y) => DropdownMenuItem(
                                                value: y,
                                                child: Text(
                                                  y == "All" ? "All Years" : y,
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontSize: 13.5),
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _selectedYear = v);
                                          _generateReport();
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: _selectedDivision,
                                      isExpanded: true,
                                      style: AppTheme.bodyMd(context)
                                          .copyWith(fontSize: 13.5),
                                      dropdownColor: dark
                                          ? const Color(0xFF1C2638)
                                          : Colors.white,
                                      decoration: InputDecoration(
                                        labelText: "Division",
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 10),
                                        filled: true,
                                        fillColor: dark
                                            ? Colors.white.withOpacity(0.05)
                                            : Colors.white.withOpacity(0.65),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppTheme.radiusMd),
                                          borderSide: BorderSide(
                                              color:
                                                  AppTheme.getBorder(context)),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppTheme.radiusMd),
                                          borderSide: BorderSide(
                                              color:
                                                  AppTheme.getBorder(context)),
                                        ),
                                      ),
                                      items: _divisions
                                          .map((d) => DropdownMenuItem(
                                                value: d,
                                                child: Text(
                                                  d == "All"
                                                      ? "All Divisions"
                                                      : "Div $d",
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontSize: 13.5),
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setState(() => _selectedDivision = v);
                                          _generateReport();
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Defaulter / All Students Filter Tabs
                        CustomCard(
                          isGlass: true,
                          borderRadius: AppTheme.radiusPill,
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(
                                      () => _showDefaultersOnly = false),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    decoration: BoxDecoration(
                                      color: !_showDefaultersOnly
                                          ? AppTheme.primary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusPill),
                                    ),
                                    child: Center(
                                      child: Text(
                                        "All Students (${_reportsData.length})",
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: !_showDefaultersOnly
                                              ? Colors.white
                                              : AppTheme.getTextSecondary(
                                                  context),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(
                                      () => _showDefaultersOnly = true),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    decoration: BoxDecoration(
                                      color: _showDefaultersOnly
                                          ? AppTheme.absentRed
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusPill),
                                    ),
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.warning_amber_rounded,
                                            size: 15,
                                            color: _showDefaultersOnly
                                                ? Colors.white
                                                : AppTheme.getTextSecondary(
                                                    context),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            "Defaulters < 85% ($defaultersCount)",
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: _showDefaultersOnly
                                                  ? Colors.white
                                                  : AppTheme.getTextSecondary(
                                                      context),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Report Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _showDefaultersOnly
                                  ? "DEFAULTER STUDENTS (< 85%)"
                                  : "ATTENDANCE SUMMARY",
                              style: AppTheme.labelUppercase(context),
                            ),
                            Text(
                              "$_totalConductedSessions session${_totalConductedSessions == 1 ? '' : 's'}",
                              style: AppTheme.bodySm(context).copyWith(
                                  fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Student Records List
                        Expanded(
                          child: _isLoading
                              ? const DaydreamPulseLoader(
                                  message: "Generating attendance report...",
                                )
                              : displayedData.isEmpty
                                  ? CustomCard(
                                      isGlass: true,
                                      borderRadius: AppTheme.radiusXl,
                                      padding: const EdgeInsets.all(24),
                                      child: Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            CategoryGradientCircle(
                                              icon: _showDefaultersOnly
                                                  ? Icons
                                                      .check_circle_outline_rounded
                                                  : Icons.analytics_outlined,
                                              colors: _showDefaultersOnly
                                                  ? [
                                                      AppTheme.presentGreen,
                                                      const Color(0xFF06B6D4)
                                                    ]
                                                  : [
                                                      AppTheme.primary,
                                                      AppTheme.aiPurple
                                                    ],
                                              size: 54,
                                            ),
                                            const SizedBox(height: 12),
                                            Text(
                                              _showDefaultersOnly
                                                  ? "No Defaulters Found!"
                                                  : "No Attendance Records Recorded",
                                              style:
                                                  AppTheme.headlineMd(context)
                                                      .copyWith(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.w500),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              _showDefaultersOnly
                                                  ? "All students are meeting the 85% attendance requirement."
                                                  : hasActiveFilters
                                                      ? "No students or conducted sessions match the selected filters."
                                                      : "Create sessions and mark attendance to see dynamic reports.",
                                              textAlign: TextAlign.center,
                                              style: AppTheme.bodySm(context),
                                            ),
                                            if (hasActiveFilters) ...[
                                              const SizedBox(height: 12),
                                              GlassTextPill(
                                                label: "Reset Filters",
                                                icon: Icons
                                                    .filter_alt_off_rounded,
                                                onTap: _resetFilters,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: displayedData.length,
                                      itemBuilder: (ctx, idx) {
                                        final item = displayedData[idx];
                                        final pct =
                                            (item['pct'] as num).toDouble();
                                        final isDefaulter =
                                            item['isDefaulter'] == true;

                                        return Padding(
                                          padding: const EdgeInsets.only(
                                              bottom: 10.0),
                                          child: CustomCard(
                                            isGlass: true,
                                            borderRadius: AppTheme.radiusLg,
                                            padding: const EdgeInsets.all(16),
                                            child: Row(
                                              children: [
                                                GlassAvatar(
                                                  initials:
                                                      item['roll'] as String,
                                                  size: 44,
                                                  textColor: isDefaulter
                                                      ? AppTheme.absentRed
                                                      : AppTheme.presentGreen,
                                                ),
                                                const SizedBox(width: 14),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              item['name']
                                                                  as String,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: AppTheme
                                                                      .bodyMd(
                                                                          context)
                                                                  .copyWith(
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600),
                                                            ),
                                                          ),
                                                          if (isDefaulter)
                                                            const Padding(
                                                              padding: EdgeInsets
                                                                  .only(
                                                                      left: 6),
                                                              child: StatusChip(
                                                                label:
                                                                    "Defaulter",
                                                                type: StatusType
                                                                    .absent,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        "Present: ${item['present']} • Absent: ${item['absent']} • Total: ${item['total']}",
                                                        style: AppTheme.bodySm(
                                                                context)
                                                            .copyWith(
                                                                fontSize: 12),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Text(
                                                  (item['total'] as int) > 0
                                                      ? "${pct.toStringAsFixed(0)}%"
                                                      : "N/A",
                                                  style: AppTheme.headlineMd(
                                                          context)
                                                      .copyWith(
                                                    fontSize: 20,
                                                    fontWeight: FontWeight.w500,
                                                    color: (item['total']
                                                                as int) ==
                                                            0
                                                        ? AppTheme
                                                            .getTextSecondary(
                                                                context)
                                                        : (isDefaulter
                                                            ? AppTheme.absentRed
                                                            : AppTheme
                                                                .presentGreen),
                                                  ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
