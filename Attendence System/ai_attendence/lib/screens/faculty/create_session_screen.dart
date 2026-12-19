import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../config/app_config.dart';
import '../../config/date_time_utils.dart';
import '../../models/session_model.dart';
import '../../models/subject_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/location_service.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import 'session_schedule_review.dart';

class CreateSessionScreen extends StatefulWidget {
  const CreateSessionScreen({super.key});

  @override
  State<CreateSessionScreen> createState() => _CreateSessionScreenState();
}

class _CreateSessionScreenState extends State<CreateSessionScreen> {
  final _formKey = GlobalKey<FormState>();

  String _selectedYear = "SE";
  String _selectedBranch = "Computer Engineering";
  String _selectedDivision = "A";
  String _selectedSubjectName = "";
  String _selectedSubjectId = "";
  final TextEditingController _roomCtrl = TextEditingController(text: "A-201");

  TimeOfDay _startTime = const TimeOfDay(hour: 10, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 11, minute: 0);
  double _allowedRadius = AppConfig.defaultAllowedRadiusMeters;

  // Location Capture State
  bool _isCapturingLocation = false;
  bool _locationVerified = false;
  double? _capturedLat;
  double? _capturedLng;
  double? _capturedAccuracy;
  String _locationStatusMsg = "Detecting current classroom GPS location...";

  final List<String> _yearOptions = ["FE", "SE", "TE", "BE"];
  final List<String> _divisionOptions = ["A", "B", "C", "D"];
  final List<String> _departmentOptions = List<String>.from(AppConfig.departments);
  List<SubjectModel> _availableSubjects = [];
  bool _isLoadingSubjects = true;

  final List<Map<String, dynamic>> _draftSessions = [];

  @override
  void initState() {
    super.initState();
    final now = DateTimeUtils.nowIst();
    _startTime = TimeOfDay(hour: now.hour, minute: now.minute);
    final endDt = now.add(const Duration(hours: 1));
    _endTime = TimeOfDay(hour: endDt.hour, minute: endDt.minute);
    _fetchFacultyLocation();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDynamicSubjects());
  }

  @override
  void dispose() {
    _roomCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDynamicSubjects() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser;
    final subIds = user?.subjectsHandled ?? [];

    final subs = await MongoDbService.getSubjects();
    if (!mounted) return;

    setState(() {
      _availableSubjects =
          subs.where((s) => s.subjectName.trim().isNotEmpty).toList();
      _isLoadingSubjects = false;

      // Include any department from faculty profile or subjects in dropdown options
      final rawFacDept = user?.department?.trim() ?? '';
      final facDept = rawFacDept.isNotEmpty
          ? AttendanceSessionModel.normalizeDepartment(
              rawFacDept, AppConfig.departments)
          : '';
      if (facDept.isNotEmpty && !_departmentOptions.contains(facDept)) {
        _departmentOptions.insert(0, facDept);
      }
      for (final s in _availableSubjects) {
        final rawSubDept = s.department.trim();
        final d = rawSubDept.isNotEmpty
            ? AttendanceSessionModel.normalizeDepartment(
                rawSubDept, AppConfig.departments)
            : '';
        if (d.isNotEmpty && !_departmentOptions.contains(d)) {
          _departmentOptions.add(d);
        }
      }

      if (facDept.isNotEmpty) {
        _selectedBranch = facDept;
      }

      if (_availableSubjects.isNotEmpty) {
        // Prefer faculty's assigned subject as initial selection if available
        final trimmedIds = subIds.map((e) => e.trim().toLowerCase()).toSet();
        final defaultSub = _availableSubjects.firstWhere(
          (s) =>
              trimmedIds.contains(s.subjectId.trim().toLowerCase()) ||
              trimmedIds.contains(s.id.trim().toLowerCase()) ||
              trimmedIds.contains(s.subjectCode.trim().toLowerCase()) ||
              trimmedIds.contains(s.subjectName.trim().toLowerCase()),
          orElse: () => _availableSubjects.first,
        );
        _selectedSubjectName = defaultSub.subjectName;
        _selectedSubjectId = defaultSub.subjectId;
        if (defaultSub.year.isNotEmpty &&
            _yearOptions.contains(defaultSub.year)) {
          _selectedYear = defaultSub.year;
        }
        if (defaultSub.department.trim().isNotEmpty && facDept.isEmpty) {
          _selectedBranch = AttendanceSessionModel.normalizeDepartment(
            defaultSub.department.trim(),
            AppConfig.departments,
          );
        }
      }
    });
  }

  void _fetchFacultyLocation() async {
    setState(() {
      _isCapturingLocation = true;
      _locationStatusMsg = "Detecting classroom location...";
    });

    final res = await LocationService.getCurrentLocation();

    if (!mounted) return;
    setState(() {
      _isCapturingLocation = false;
      if (res.isSuccess && res.latitude != null) {
        _locationVerified = true;
        _capturedLat = res.latitude;
        _capturedLng = res.longitude;
        _capturedAccuracy = res.accuracy;
        _locationStatusMsg =
            "Classroom location verified ✓ (${res.accuracy?.toStringAsFixed(1)}m accuracy)";
      } else {
        _locationVerified = false;
        _locationStatusMsg = res.errorMessage.isNotEmpty
            ? res.errorMessage
            : "Unable to detect GPS. Tap to retry.";
      }
    });
  }

  Future<void> _selectTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      builder: (ctx, child) {
        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: false),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
          // Auto-adjust end time to +1 hour when start changes
          final sMinutes = picked.hour * 60 + picked.minute;
          final eMinutes = _endTime.hour * 60 + _endTime.minute;
          if (eMinutes == sMinutes || eMinutes < sMinutes) {
            _endTime =
                TimeOfDay(hour: (picked.hour + 1) % 24, minute: picked.minute);
          }
        } else {
          _endTime = picked;
        }
      });
    }
  }

  void _onAddSessionToDraft() {
    if (!_formKey.currentState!.validate()) return;

    // Validate time (supports full 24-hour AM/PM slots including overnight midnight wrap)
    final sMinutes = _startTime.hour * 60 + _startTime.minute;
    final eMinutes = _endTime.hour * 60 + _endTime.minute;
    if (eMinutes == sMinutes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Session end time cannot be the same as start time."),
          backgroundColor: AppTheme.absentRed,
        ),
      );
      return;
    }

    if (!_locationVerified || _capturedLat == null || _capturedLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Location verification required. Please enable GPS."),
          backgroundColor: AppTheme.warningOrange,
        ),
      );
      return;
    }

    final now = DateTimeUtils.nowIst();
    final start = DateTime(
        now.year, now.month, now.day, _startTime.hour, _startTime.minute);
    var end =
        DateTime(now.year, now.month, now.day, _endTime.hour, _endTime.minute);
    if (!end.isAfter(start)) {
      end = end.add(const Duration(days: 1));
    }

    setState(() {
      _draftSessions.add({
        'year': _selectedYear,
        'branch': _selectedBranch,
        'division': _selectedDivision,
        'subject':
            _selectedSubjectName.isNotEmpty ? _selectedSubjectName : "Subject",
        'subjectId': _selectedSubjectId,
        'room': _roomCtrl.text.trim().isNotEmpty
            ? _roomCtrl.text.trim()
            : "Classroom",
        'startTime': start,
        'endTime': end,
        'latitude': _capturedLat!,
        'longitude': _capturedLng!,
        'accuracy': _capturedAccuracy ?? 10.0,
        'allowedRadius': _allowedRadius,
      });
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Session added to today's schedule draft ✓"),
        backgroundColor: AppTheme.presentGreen,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          child: Column(
            children: [
              const DaydreamTopBar(
                eyebrow: "FACULTY SCHEDULE",
                title: "Create Session",
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const EyebrowHeadline(
                          eyebrow: "GEOFENCED LECTURE",
                          title: "Publish Session",
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Captures classroom GPS coordinates to verify attending students in real-time.",
                          style: AppTheme.bodySm(context),
                        ),
                        const SizedBox(height: 20),

                        // Location Verification Status Box (Glassmorphic)
                        CustomCard(
                          isGlass: true,
                          borderRadius: AppTheme.radiusLg,
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              _isCapturingLocation
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: AppTheme.primary),
                                    )
                                  : CategoryGradientCircle(
                                      icon: _locationVerified
                                          ? Icons.location_on_outlined
                                          : Icons.location_off_outlined,
                                      colors: _locationVerified
                                          ? [
                                              AppTheme.presentGreen,
                                              const Color(0xFF06B6D4)
                                            ]
                                          : [
                                              AppTheme.warningOrange,
                                              const Color(0xFFF97316)
                                            ],
                                      size: 42,
                                    ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _locationVerified
                                          ? "GPS VERIFIED"
                                          : "LOCATION PENDING",
                                      style: AppTheme.labelUppercase(
                                        context,
                                        color: _locationVerified
                                            ? AppTheme.presentGreen
                                            : AppTheme.warningOrange,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      _locationStatusMsg,
                                      style: AppTheme.bodySm(context)
                                          .copyWith(fontSize: 12),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              GlassIconButton(
                                icon: Icons.refresh_rounded,
                                tooltip: "Refresh Location",
                                onTap: _fetchFacultyLocation,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Session Details Card
                        CustomCard(
                          isGlass: true,
                          borderRadius: AppTheme.radiusXl,
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Subject Selector (Dynamic from MongoDB)
                              Text(
                                "SUBJECT",
                                style: AppTheme.labelUppercase(context),
                              ),
                              const SizedBox(height: 8),
                              if (_isLoadingSubjects)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: LinearProgressIndicator(),
                                )
                              else if (_availableSubjects.isEmpty)
                                TextFormField(
                                  initialValue: _selectedSubjectName,
                                  style: AppTheme.bodyMd(context),
                                  decoration: InputDecoration(
                                    hintText: "Enter subject name",
                                    prefixIcon: const Icon(
                                        Icons.menu_book_outlined,
                                        color: AppTheme.primary),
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
                                  onChanged: (val) {
                                    _selectedSubjectName = val.trim();
                                    _selectedSubjectId = val.trim();
                                  },
                                  validator: (val) =>
                                      val == null || val.trim().isEmpty
                                          ? "Please enter subject"
                                          : null,
                                )
                              else
                                DropdownButtonFormField<String>(
                                  value: _selectedSubjectId.isNotEmpty
                                      ? _selectedSubjectId
                                      : _availableSubjects.first.subjectId,
                                  isExpanded: true,
                                  style: AppTheme.bodyMd(context),
                                  dropdownColor: dark
                                      ? const Color(0xFF1C2638)
                                      : Colors.white,
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(
                                        Icons.menu_book_outlined,
                                        color: AppTheme.primary),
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
                                  selectedItemBuilder: (ctx) {
                                    return _availableSubjects.map((sub) {
                                      final label = sub.subjectName.isNotEmpty
                                          ? (sub.subjectCode.isNotEmpty
                                              ? "${sub.subjectName} (${sub.subjectCode})"
                                              : sub.subjectName)
                                          : (sub.subjectCode.isNotEmpty
                                              ? sub.subjectCode
                                              : sub.subjectId);
                                      return Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          label,
                                          style: AppTheme.bodyMd(context)
                                              .copyWith(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }).toList();
                                  },
                                  items: _availableSubjects.map((sub) {
                                    final label = sub.subjectName.isNotEmpty
                                        ? (sub.subjectCode.isNotEmpty
                                            ? "${sub.subjectName} (${sub.subjectCode})"
                                            : sub.subjectName)
                                        : (sub.subjectCode.isNotEmpty
                                            ? sub.subjectCode
                                            : sub.subjectId);
                                    return DropdownMenuItem<String>(
                                      value: sub.subjectId,
                                      child: Text(
                                        label,
                                        style: AppTheme.bodyMd(context)
                                            .copyWith(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      final matched =
                                          _availableSubjects.firstWhere(
                                              (s) => s.subjectId == val);
                                      setState(() {
                                        _selectedSubjectId = val;
                                        _selectedSubjectName =
                                            matched.subjectName.isNotEmpty
                                                ? matched.subjectName
                                                : matched.subjectCode;
                                        if (matched.year.isNotEmpty &&
                                            _yearOptions
                                                .contains(matched.year)) {
                                          _selectedYear = matched.year;
                                        }
                                      });
                                    }
                                  },
                                ),
                              const SizedBox(height: 16),

                              // Department Dropdown (supports cross-department lectures)
                              Text(
                                "DEPARTMENT",
                                style: AppTheme.labelUppercase(context),
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value:
                                    _departmentOptions.contains(_selectedBranch)
                                        ? _selectedBranch
                                        : _departmentOptions.first,
                                isExpanded: true,
                                style: AppTheme.bodyMd(context),
                                dropdownColor: dark
                                    ? const Color(0xFF1C2638)
                                    : Colors.white,
                                decoration: InputDecoration(
                                  prefixIcon: const Icon(
                                      Icons.apartment_outlined,
                                      color: AppTheme.primary,
                                      size: 20),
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
                                items: _departmentOptions.map((dept) {
                                  return DropdownMenuItem(
                                    value: dept,
                                    child: Text(
                                      dept,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.bodyMd(context)
                                          .copyWith(fontSize: 14),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedBranch = val);
                                  }
                                },
                              ),
                              const SizedBox(height: 16),

                              // Year & Division Row
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          "YEAR",
                                          style:
                                              AppTheme.labelUppercase(context),
                                        ),
                                        const SizedBox(height: 8),
                                        DropdownButtonFormField<String>(
                                          value: _selectedYear,
                                          isExpanded: true,
                                          style: AppTheme.bodyMd(context),
                                          dropdownColor: dark
                                              ? const Color(0xFF1C2638)
                                              : Colors.white,
                                          decoration: InputDecoration(
                                            filled: true,
                                            fillColor: dark
                                                ? Colors.white.withOpacity(0.05)
                                                : Colors.white
                                                    .withOpacity(0.65),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusMd),
                                              borderSide: BorderSide(
                                                  color: AppTheme.getBorder(
                                                      context)),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusMd),
                                              borderSide: BorderSide(
                                                  color: AppTheme.getBorder(
                                                      context)),
                                            ),
                                          ),
                                          items: _yearOptions.map((y) {
                                            return DropdownMenuItem(
                                              value: y,
                                              child: Text(y,
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontSize: 14)),
                                            );
                                          }).toList(),
                                          onChanged: (val) => setState(() =>
                                              _selectedYear = val ?? "SE"),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          "DIVISION",
                                          style:
                                              AppTheme.labelUppercase(context),
                                        ),
                                        const SizedBox(height: 8),
                                        DropdownButtonFormField<String>(
                                          value: _selectedDivision,
                                          isExpanded: true,
                                          style: AppTheme.bodyMd(context),
                                          dropdownColor: dark
                                              ? const Color(0xFF1C2638)
                                              : Colors.white,
                                          decoration: InputDecoration(
                                            filled: true,
                                            fillColor: dark
                                                ? Colors.white.withOpacity(0.05)
                                                : Colors.white
                                                    .withOpacity(0.65),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusMd),
                                              borderSide: BorderSide(
                                                  color: AppTheme.getBorder(
                                                      context)),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusMd),
                                              borderSide: BorderSide(
                                                  color: AppTheme.getBorder(
                                                      context)),
                                            ),
                                          ),
                                          items: _divisionOptions.map((d) {
                                            return DropdownMenuItem(
                                              value: d,
                                              child: Text("Div $d",
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontSize: 14)),
                                            );
                                          }).toList(),
                                          onChanged: (val) => setState(() =>
                                              _selectedDivision = val ?? "A"),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Classroom / Room Input
                              Text(
                                "CLASSROOM / LAB ROOM",
                                style: AppTheme.labelUppercase(context),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _roomCtrl,
                                style: AppTheme.bodyMd(context),
                                decoration: InputDecoration(
                                  hintText: "e.g. Room A-201 or Lab C-102",
                                  prefixIcon: const Icon(
                                      Icons.meeting_room_outlined,
                                      color: AppTheme.primary),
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
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                        ? "Please specify room"
                                        : null,
                              ),
                              const SizedBox(height: 16),

                              // Time Selectors
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          "START TIME",
                                          style:
                                              AppTheme.labelUppercase(context),
                                        ),
                                        const SizedBox(height: 8),
                                        InkWell(
                                          onTap: () => _selectTime(true),
                                          borderRadius: BorderRadius.circular(
                                              AppTheme.radiusMd),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 14),
                                            decoration: BoxDecoration(
                                              color: dark
                                                  ? Colors.white
                                                      .withOpacity(0.05)
                                                  : Colors.white
                                                      .withOpacity(0.65),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusMd),
                                              border: Border.all(
                                                  color: AppTheme.getBorder(
                                                      context)),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  _startTime.format(context),
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600),
                                                ),
                                                const Icon(
                                                    Icons.access_time_outlined,
                                                    size: 18,
                                                    color: AppTheme.primary),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          "END TIME",
                                          style:
                                              AppTheme.labelUppercase(context),
                                        ),
                                        const SizedBox(height: 8),
                                        InkWell(
                                          onTap: () => _selectTime(false),
                                          borderRadius: BorderRadius.circular(
                                              AppTheme.radiusMd),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12, vertical: 14),
                                            decoration: BoxDecoration(
                                              color: dark
                                                  ? Colors.white
                                                      .withOpacity(0.05)
                                                  : Colors.white
                                                      .withOpacity(0.65),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      AppTheme.radiusMd),
                                              border: Border.all(
                                                  color: AppTheme.getBorder(
                                                      context)),
                                            ),
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  _endTime.format(context),
                                                  style:
                                                      AppTheme.bodyMd(context)
                                                          .copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600),
                                                ),
                                                const Icon(Icons.timer_outlined,
                                                    size: 18,
                                                    color: AppTheme.aiPurple),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),

                              // GPS Geofence Radius Slider
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "GEOFENCE RADIUS",
                                    style: AppTheme.labelUppercase(context),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primary.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(
                                          AppTheme.radiusPill),
                                    ),
                                    child: Text(
                                      "${_allowedRadius.toInt()} m",
                                      style: AppTheme.labelMd(context).copyWith(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _allowedRadius,
                                min: 30,
                                max: 250,
                                divisions: 22,
                                activeColor: AppTheme.primary,
                                inactiveColor:
                                    AppTheme.primary.withOpacity(0.18),
                                onChanged: (val) =>
                                    setState(() => _allowedRadius = val),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Button: Add to Draft
                        CustomButton(
                          text: "Add to Schedule Draft",
                          icon: Icons.add_rounded,
                          isSecondary: true,
                          onPressed: _onAddSessionToDraft,
                        ),
                        const SizedBox(height: 22),

                        // Draft Sessions Preview List
                        if (_draftSessions.isNotEmpty) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "SCHEDULED DRAFTS (${_draftSessions.length})",
                                style: AppTheme.labelUppercase(context),
                              ),
                              GlassTextPill(
                                label: "Clear All",
                                onTap: () =>
                                    setState(() => _draftSessions.clear()),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ..._draftSessions.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final sess = entry.value;
                            final sTime =
                                DateFormat('hh:mm a').format(sess['startTime']);
                            final eTime =
                                DateFormat('hh:mm a').format(sess['endTime']);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: CustomCard(
                                isGlass: true,
                                borderRadius: AppTheme.radiusLg,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    CategoryGradientCircle(
                                      icon: Icons.event_note_outlined,
                                      colors: [
                                        AppTheme.primary,
                                        AppTheme.aiPurple
                                      ],
                                      size: 40,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            sess['subject'],
                                            style: AppTheme.bodyMd(context)
                                                .copyWith(
                                                    fontWeight:
                                                        FontWeight.w600),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            "#${idx + 1} • ${sess['year']} - Div ${sess['division']} • ${sess['room']} ($sTime - $eTime)",
                                            style: AppTheme.bodySm(context)
                                                .copyWith(fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                    GlassIconButton(
                                      icon: Icons.delete_outline_rounded,
                                      iconColor: AppTheme.absentRed,
                                      size: 36,
                                      onTap: () => setState(
                                          () => _draftSessions.removeAt(idx)),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 14),
                          CustomButton(
                            text: "Review & Publish (${_draftSessions.length})",
                            icon: Icons.publish_outlined,
                            isAiStyle: true,
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => SessionScheduleReviewScreen(
                                      sessions: _draftSessions),
                                ),
                              );
                            },
                          ),
                        ],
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
