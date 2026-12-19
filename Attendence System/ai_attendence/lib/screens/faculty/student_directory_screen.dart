import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../models/user_model.dart';
import '../../models/session_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';
import '../../widgets/status_chip.dart';
import 'student_details_screen.dart';

class StudentDirectoryScreen extends StatefulWidget {
  final bool isActiveTab;

  const StudentDirectoryScreen({super.key, this.isActiveTab = true});

  @override
  State<StudentDirectoryScreen> createState() => _StudentDirectoryScreenState();
}

class _StudentDirectoryScreenState extends State<StudentDirectoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounceTimer;

  List<UserModel> _allStudents = [];
  List<AttendanceSessionModel> _allSessions = [];
  Map<String, int> _studentPresentCountMap = {};
  Map<String, int> _classConductedCountMap = {};

  bool _isLoading = true;
  String _searchQuery = '';

  // Filter state
  String _selectedYear = 'All';
  String _selectedDivision = 'All';
  String _selectedDepartment = 'All';
  String _selectedStatus = 'All'; // 'All', 'Active', 'Inactive'
  String _selectedSubject = 'All';

  List<String> _facultySubjects = [];

  @override
  void initState() {
    super.initState();
    MongoDbService.dbChangeVersion.addListener(_onDbChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  @override
  void didUpdateWidget(covariant StudentDirectoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActiveTab && !oldWidget.isActiveTab) {
      _loadData(silent: _allStudents.isNotEmpty);
    }
  }

  void _onDbChanged() {
    if (!mounted) return;
    if (widget.isActiveTab) {
      _loadData(silent: _allStudents.isNotEmpty);
    }
  }

  @override
  void dispose() {
    MongoDbService.dbChangeVersion.removeListener(_onDbChanged);
    _searchCtrl.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent || _allStudents.isEmpty) {
      setState(() => _isLoading = true);
    }

    try {
      // 1. Fetch all subjects directly from MongoDB subjects collection
      final allSubjectNames = await MongoDbService.getAllSubjectNames();
      _facultySubjects = allSubjectNames
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

      // 2. Load all students directly from MongoDB
      final students = await MongoDbService.getAllStudents();

      // 3. Load sessions to compute dynamic attendance percentage
      final now = DateTime.now();
      final sessions = await MongoDbService.getSessionsForStudentClass(
          year: '', division: '');
      final conductedSessions = sessions.where((s) {
        return s.endTime.isBefore(now) ||
            s.calculatedStatus == SessionStatus.expired ||
            s.calculatedStatus == SessionStatus.closed;
      }).toList();

      // 4. Batch query records for these sessions
      final sessionIds = conductedSessions.map((s) => s.sessionId).toList();
      final records = await MongoDbService.getRecordsForSessions(sessionIds);

      // Build count maps
      final presentMap = <String, int>{};
      for (final r in records) {
        if (r.status.toLowerCase() == 'present') {
          final rRoll = r.rollNumber.trim().toLowerCase();
          final rStu = r.studentId.trim().toLowerCase();
          if (rRoll.isNotEmpty)
            presentMap[rRoll] = (presentMap[rRoll] ?? 0) + 1;
          if (rStu.isNotEmpty) presentMap[rStu] = (presentMap[rStu] ?? 0) + 1;
        }
      }

      // Compute conducted sessions per class key
      final classCountMap = <String, int>{};
      for (final s in conductedSessions) {
        final key =
            '${s.year.trim().toLowerCase()}_${s.division.trim().toLowerCase()}';
        classCountMap[key] = (classCountMap[key] ?? 0) + 1;
      }

      if (mounted) {
        setState(() {
          _allStudents = students;
          _allSessions = conductedSessions;
          _studentPresentCountMap = presentMap;
          _classConductedCountMap = classCountMap;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[StudentDirectoryScreen] _loadData error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        setState(() {
          _searchQuery = query.trim();
        });
      }
    });
  }

  // Calculate attendance percentage for a student
  double _calculateStudentAttendancePct(UserModel student) {
    final rollKey = (student.rollNumber ?? '').trim().toLowerCase();
    final idKey = (student.studentId ?? student.id).trim().toLowerCase();

    final presentCount =
        _studentPresentCountMap[rollKey] ?? _studentPresentCountMap[idKey] ?? 0;

    // Applicable conducted classes for this student's year and division
    final classKey =
        '${(student.year ?? '').trim().toLowerCase()}_${(student.division ?? '').trim().toLowerCase()}';
    int totalApplicable = _classConductedCountMap[classKey] ?? 0;

    if (totalApplicable == 0) {
      totalApplicable = _allSessions.length;
    }

    if (totalApplicable == 0) {
      return presentCount > 0 ? 100.0 : 0.0;
    }

    final pct = (presentCount / totalApplicable) * 100.0;
    return pct > 100.0 ? 100.0 : pct;
  }

  // Filter students based on search and filters
  List<UserModel> _getFilteredStudents() {
    return _allStudents.where((stu) {
      // 1. Search Query (Name, Roll, Email, ID)
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final name = stu.name.toLowerCase();
        final roll = (stu.rollNumber ?? '').toLowerCase();
        final email = stu.email.toLowerCase();
        final stuId = (stu.studentId ?? stu.id).toLowerCase();

        final matches = name.contains(q) ||
            roll.contains(q) ||
            email.contains(q) ||
            stuId.contains(q);
        if (!matches) return false;
      }

      // 2. Year Filter
      if (_selectedYear != 'All') {
        final sYear = (stu.year ?? '').trim().toUpperCase();
        if (sYear != _selectedYear.toUpperCase()) return false;
      }

      // 3. Division Filter
      if (_selectedDivision != 'All') {
        final sDiv = (stu.division ?? '').trim().toUpperCase();
        if (sDiv != _selectedDivision.toUpperCase()) return false;
      }

      // 4. Department Filter
      if (_selectedDepartment != 'All') {
        if (!AttendanceSessionModel.departmentsMatch(
          stu.department ?? '',
          _selectedDepartment,
        )) return false;
      }

      // 5. Status Filter
      if (_selectedStatus == 'Active' && !stu.isActive) return false;
      if (_selectedStatus == 'Inactive' && stu.isActive) return false;

      // 6. Subject Filter
      if (_selectedSubject != 'All') {
        final stuYear = (stu.year ?? '').trim().toLowerCase();
        final stuDiv = (stu.division ?? '').trim().toLowerCase();
        final hasSubjectSession = _allSessions.any((s) {
          final sSub = s.subject.trim().toLowerCase();
          final sSubId = s.subjectId.trim().toLowerCase();
          final target = _selectedSubject.trim().toLowerCase();
          final matchesSubject =
              sSub == target || sSubId == target || sSub.contains(target);
          if (!matchesSubject) return false;
          if (stuYear.isNotEmpty && s.year.trim().toLowerCase() != stuYear)
            return false;
          if (stuDiv.isNotEmpty && s.division.trim().toLowerCase() != stuDiv)
            return false;
          return true;
        });
        if (!hasSubjectSession) return false;
      }

      return true;
    }).toList();
  }

  int get _activeFilterCount {
    int count = 0;
    if (_selectedYear != 'All') count++;
    if (_selectedDivision != 'All') count++;
    if (_selectedDepartment != 'All') count++;
    if (_selectedStatus != 'All') count++;
    if (_selectedSubject != 'All') count++;
    return count;
  }

  void _showFilterBottomSheet() {
    final dark = AppTheme.isDark(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => ClipRRect(
          borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusXl)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: dark
                    ? const Color(0xFF151E30).withOpacity(0.88)
                    : Colors.white.withOpacity(0.86),
                borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppTheme.radiusXl)),
                border: Border.all(
                  color: AppTheme.getBorder(context),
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
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: AppTheme.getTextSecondary(context)
                            .withOpacity(0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const EyebrowHeadline(
                        eyebrow: "REFINE ROSTER",
                        title: "Filter Students",
                      ),
                      if (_activeFilterCount > 0)
                        GlassTextPill(
                          label: "Reset All",
                          onTap: () {
                            setModalState(() {
                              _selectedYear = 'All';
                              _selectedDivision = 'All';
                              _selectedDepartment = 'All';
                              _selectedStatus = 'All';
                              _selectedSubject = 'All';
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Year Selector
                  Text("ACADEMIC YEAR",
                      style: AppTheme.labelUppercase(context)),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'FE', 'SE', 'TE', 'BE'].map((yr) {
                        final isSel = _selectedYear == yr;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(yr),
                            selected: isSel,
                            onSelected: (val) {
                              if (val) setModalState(() => _selectedYear = yr);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Division Selector
                  Text("CLASS DIVISION",
                      style: AppTheme.labelUppercase(context)),
                  const SizedBox(height: 8),
                  Row(
                    children: ['All', 'A', 'B', 'C'].map((div) {
                      final isSel = _selectedDivision == div;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text("Div $div"),
                          selected: isSel,
                          onSelected: (val) {
                            if (val)
                              setModalState(() => _selectedDivision = div);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Department Selector (Dropdown)
                  Text("DEPARTMENT", style: AppTheme.labelUppercase(context)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: ['All', ...AppConfig.departments]
                            .contains(_selectedDepartment)
                        ? _selectedDepartment
                        : 'All',
                    isExpanded: true,
                    style: AppTheme.bodyMd(context).copyWith(fontSize: 13.5),
                    dropdownColor:
                        dark ? const Color(0xFF1C2638) : Colors.white,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(
                        Icons.apartment_outlined,
                        size: 18,
                        color: AppTheme.primary,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      filled: true,
                      fillColor: dark
                          ? Colors.white.withOpacity(0.05)
                          : Colors.white.withOpacity(0.65),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        borderSide:
                            BorderSide(color: AppTheme.getBorder(context)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        borderSide:
                            BorderSide(color: AppTheme.getBorder(context)),
                      ),
                    ),
                    items: ['All', ...AppConfig.departments].map((dept) {
                      return DropdownMenuItem<String>(
                        value: dept,
                        child: Text(
                          dept == 'All' ? 'All Departments' : dept,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTheme.bodyMd(context).copyWith(fontSize: 13.5),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => _selectedDepartment = val);
                      }
                    },
                  ),
                  const SizedBox(height: 14),

                  // Status Selector
                  Text("STUDENT STATUS",
                      style: AppTheme.labelUppercase(context)),
                  const SizedBox(height: 8),
                  Row(
                    children: ['All', 'Active', 'Inactive'].map((st) {
                      final isSel = _selectedStatus == st;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          label: Text(st),
                          selected: isSel,
                          onSelected: (val) {
                            if (val) setModalState(() => _selectedStatus = st);
                          },
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Subject Selector
                  if (_facultySubjects.isNotEmpty) ...[
                    Text("SUBJECT", style: AppTheme.labelUppercase(context)),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['All', ..._facultySubjects].map((sub) {
                          final isSel = _selectedSubject == sub;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(sub),
                              selected: isSel,
                              onSelected: (val) {
                                if (val)
                                  setModalState(() => _selectedSubject = sub);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  const SizedBox(height: 10),

                  CustomButton(
                    text: "Apply Filters",
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final auth = Provider.of<AuthProvider>(context);
    final facultyUser = auth.currentUser;

    final filteredStudents = _getFilteredStudents();

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              DaydreamTopBar(
                eyebrow: "FACULTY DIRECTORY",
                title: "Student Directory",
                showBack: false,
                actions: [
                  GlassIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: "Refresh student data",
                    onTap: () async {
                      await _loadData();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                "Student directory refreshed from database ✓"),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
              // Search and Filter Bar Section
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusMd,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 2),
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: _onSearchChanged,
                          style: AppTheme.bodyMd(context),
                          decoration: InputDecoration(
                            hintText: "Search name, roll, email, ID...",
                            hintStyle:
                                AppTheme.bodySm(context).copyWith(fontSize: 13),
                            prefixIcon: const Icon(Icons.search_rounded,
                                size: 20, color: AppTheme.primary),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded,
                                        size: 18),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _onSearchChanged('');
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            fillColor: Colors.transparent,
                            filled: false,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Stack(
                      children: [
                        GlassIconButton(
                          icon: Icons.tune_rounded,
                          tooltip: "Filter students",
                          iconColor: _activeFilterCount > 0
                              ? AppTheme.primary
                              : AppTheme.getTextPrimary(context),
                          size: 48,
                          onTap: _showFilterBottomSheet,
                        ),
                        if (_activeFilterCount > 0)
                          Positioned(
                            right: 2,
                            top: 2,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: const BoxDecoration(
                                color: AppTheme.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                "$_activeFilterCount",
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // Count Header & Subtitle
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _isLoading
                          ? "LOADING STUDENTS..."
                          : "${filteredStudents.length} STUDENT${filteredStudents.length == 1 ? '' : 'S'}${_activeFilterCount > 0 || _searchQuery.isNotEmpty ? ' (FILTERED)' : ''}",
                      style: AppTheme.labelUppercase(context),
                    ),
                    if (_activeFilterCount > 0 || _searchQuery.isNotEmpty)
                      GlassTextPill(
                        label: "Reset Filters",
                        onTap: () {
                          setState(() {
                            _searchCtrl.clear();
                            _searchQuery = '';
                            _selectedYear = 'All';
                            _selectedDivision = 'All';
                            _selectedDepartment = 'All';
                            _selectedStatus = 'All';
                            _selectedSubject = 'All';
                          });
                        },
                      ),
                  ],
                ),
              ),

              // Students List View
              Expanded(
                child: _isLoading
                    ? const DaydreamPulseLoader(
                        message: "Loading student directory...",
                      )
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: filteredStudents.isEmpty
                            ? SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(24),
                                child: CustomCard(
                                  isGlass: true,
                                  borderRadius: AppTheme.radiusXl,
                                  padding: const EdgeInsets.all(28),
                                  child: Center(
                                    child: Column(
                                      children: [
                                        CategoryGradientCircle(
                                          icon: Icons.person_search_outlined,
                                          colors: [
                                            AppTheme.primary,
                                            AppTheme.aiPurple
                                          ],
                                          size: 56,
                                        ),
                                        const SizedBox(height: 14),
                                        Text(
                                          _searchQuery.isNotEmpty
                                              ? "No students match your search."
                                              : "No students found.",
                                          style: AppTheme.headlineMd(context)
                                              .copyWith(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w500),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          "Try changing search keywords or resetting filters.",
                                          textAlign: TextAlign.center,
                                          style: AppTheme.bodySm(context),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 124),
                                itemCount: filteredStudents.length,
                                itemBuilder: (ctx, idx) {
                                  final stu = filteredStudents[idx];
                                  final pct =
                                      _calculateStudentAttendancePct(stu);
                                  final isGoodAttendance = pct >= 85.0;
                                  final initials = stu.name.isNotEmpty
                                      ? stu.name
                                          .trim()
                                          .split(' ')
                                          .map((e) => e.isNotEmpty ? e[0] : '')
                                          .take(2)
                                          .join()
                                          .toUpperCase()
                                      : 'ST';

                                  return Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: 10.0),
                                    child: CustomCard(
                                      isGlass: true,
                                      borderRadius: AppTheme.radiusLg,
                                      padding: const EdgeInsets.all(16),
                                      onTap: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                StudentDetailsScreen(
                                              student: stu,
                                              facultyUser: facultyUser,
                                            ),
                                          ),
                                        );
                                        // Refresh list when returning in case attendance was updated
                                        _loadData(silent: true);
                                      },
                                      child: Row(
                                        children: [
                                          GlassAvatar(
                                            initials: initials,
                                            size: 48,
                                            textColor: AppTheme.primary,
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        stu.name.isNotEmpty
                                                            ? stu.name
                                                            : "Student",
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: AppTheme.bodyMd(
                                                                context)
                                                            .copyWith(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600),
                                                      ),
                                                    ),
                                                    if (stu.rollNumber
                                                            ?.isNotEmpty ==
                                                        true)
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 8,
                                                                vertical: 3),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: AppTheme
                                                              .primary
                                                              .withOpacity(dark
                                                                  ? 0.22
                                                                  : 0.12),
                                                          borderRadius: BorderRadius
                                                              .circular(AppTheme
                                                                  .radiusPill),
                                                        ),
                                                        child: Text(
                                                          "Roll ${stu.rollNumber}",
                                                          style:
                                                              AppTheme.monoCode(
                                                                      context)
                                                                  .copyWith(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: AppTheme
                                                                .primary,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  "${stu.year ?? 'SE'} • Div ${stu.division ?? 'A'} • ${stu.department ?? 'Computer'}",
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style:
                                                      AppTheme.bodySm(context)
                                                          .copyWith(
                                                              fontSize: 12),
                                                ),
                                                const SizedBox(height: 8),
                                                Row(
                                                  children: [
                                                    StatusChip(
                                                      label:
                                                          "${pct.toStringAsFixed(0)}% • ${isGoodAttendance ? 'Good' : 'Defaulter'}",
                                                      type: isGoodAttendance
                                                          ? StatusType.present
                                                          : StatusType.absent,
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.arrow_forward_ios_rounded,
                                            size: 14,
                                            color: AppTheme.getTextSecondary(
                                                    context)
                                                .withOpacity(0.6),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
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
