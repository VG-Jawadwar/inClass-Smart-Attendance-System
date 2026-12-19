import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() => _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  String _selectedSubjectFilter = "All Subjects";
  String _selectedStatusFilter = "All Status";
  String _selectedMonthFilter = "All Months";

  final List<String> _statuses = ["All Status", "Present", "Absent"];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final att = Provider.of<AttendanceProvider>(context, listen: false);
      final user = auth.currentUser;
      if (user != null && !att.isDbLoaded && !att.isLoading) {
        att.loadAllStudentData(user);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final att = Provider.of<AttendanceProvider>(context);
    final user = auth.currentUser;
    final records = att.studentHistoryRecords;

    // Dynamically derive subjects from available subjects and records
    final dynamicSubjects = <String>{"All Subjects"};
    dynamicSubjects.addAll(att.availableSubjects);
    for (final r in records) {
      if (r.subject.isNotEmpty) dynamicSubjects.add(r.subject);
    }
    final subjectList = dynamicSubjects.toList();

    // Dynamically derive months ONLY from actual attendance records (Rule #14)
    final dynamicMonths = <String>{"All Months"};
    for (final r in records) {
      final monthStr = DateFormat('MMMM yyyy').format(r.timestamp);
      dynamicMonths.add(monthStr);
    }
    final monthList = dynamicMonths.toList();

    final activeSubjectFilter = subjectList.contains(_selectedSubjectFilter)
        ? _selectedSubjectFilter
        : "All Subjects";

    final activeMonthFilter = monthList.contains(_selectedMonthFilter)
        ? _selectedMonthFilter
        : "All Months";

    final filteredRecords = records.where((r) {
      final matchesSub = activeSubjectFilter == "All Subjects" || r.subject == activeSubjectFilter;
      final matchesStat = _selectedStatusFilter == "All Status" || r.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
      final monthStr = DateFormat('MMMM yyyy').format(r.timestamp);
      final matchesMonth = activeMonthFilter == "All Months" || monthStr == activeMonthFilter;
      return matchesSub && matchesStat && matchesMonth;
    }).toList();

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            DaydreamTopBar(
              eyebrow: "Records",
              title: "Attendance History",
              actions: [
                GlassIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: "Refresh attendance history",
                  onTap: user == null || att.isLoading
                      ? null
                      : () async {
                          final freshUser = await auth.refreshCurrentUser() ?? user;
                          await att.loadAllStudentData(freshUser);
                        },
                ),
              ],
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: RefreshIndicator(
                  color: AppTheme.primary,
                  onRefresh: () async {
                    final freshUser = await auth.refreshCurrentUser() ?? user;
                    if (freshUser != null) {
                      await att.loadAllStudentData(freshUser);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 16, AppTheme.gutter, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                // Filters Row: Subject + Status
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        value: activeSubjectFilter,
                        isExpanded: true,
                        dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: subjectList
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    s,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedSubjectFilter = v!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: _selectedStatusFilter,
                        dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: _statuses
                            .map((st) => DropdownMenuItem(
                                  value: st,
                                  child: Text(st, style: const TextStyle(fontSize: 12)),
                                ))
                            .toList(),
                        onChanged: (v) => setState(() => _selectedStatusFilter = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Month Filter Row (Rule #14)
                if (monthList.length > 1) ...[
                  DropdownButtonFormField<String>(
                    value: activeMonthFilter,
                    dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.calendar_month_outlined, size: 18),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: monthList
                        .map((m) => DropdownMenuItem(
                              value: m,
                              child: Text(m, style: const TextStyle(fontSize: 12)),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedMonthFilter = v!),
                  ),
                  const SizedBox(height: 14),
                ],

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("ACTIVITY LOGS", style: AppTheme.labelUppercase(context)),
                        const SizedBox(height: 2),
                        Text("Past Attendance", style: AppTheme.headlineMd(context)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.getGlassSurface(context, opacity: 0.50),
                        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                        border: Border.all(color: AppTheme.getBorder(context)),
                      ),
                      child: Text(
                        "${filteredRecords.length} Entries",
                        style: AppTheme.captionStyle(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Expanded(
                  child: att.isLoading && records.isEmpty
                      ? const DaydreamPulseLoader(
                          message: "Loading attendance history...",
                        )
                      : filteredRecords.isEmpty
                      ? CustomCard(
                          padding: const EdgeInsets.all(28),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.history_toggle_off, size: 48, color: AppTheme.getTextSecondary(context)),
                                const SizedBox(height: 12),
                                Text(
                                  "No Records Match Filters",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppTheme.getTextPrimary(context),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "No verified attendance records found for the selected subject and date range.",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondary(context)),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: filteredRecords.length,
                          itemBuilder: (ctx, idx) {
                            final rec = filteredRecords[idx];
                            final dateStr = DateFormat('dd MMM yyyy').format(rec.timestamp);
                            final timeStr = DateFormat('hh:mm a').format(rec.timestamp);
                            final isPresent = rec.status.toLowerCase() == 'present';

                            return DaydreamEntrance(
                              index: idx.clamp(0, 8),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 10.0),
                                child: CustomCard(
                                isGlass: true,
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: isPresent
                                            ? AppTheme.getStatusPresentBg(context)
                                            : AppTheme.getStatusAbsentBg(context),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            DateFormat('dd').format(rec.timestamp),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                              color: isPresent
                                                  ? AppTheme.presentGreen
                                                  : AppTheme.absentRed,
                                            ),
                                          ),
                                          Text(
                                            DateFormat('MMM').format(rec.timestamp),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 11,
                                              color: isPresent
                                                  ? AppTheme.presentGreen
                                                  : AppTheme.absentRed,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            rec.subject,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.getTextPrimary(context),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            "$dateStr • $timeStr",
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.getTextSecondary(context),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            rec.room.isNotEmpty
                                                ? "Session: ${rec.sessionId} • ${rec.room}"
                                                : "Session: ${rec.sessionId}",
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.getTextSecondary(context).withOpacity(0.8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusChip(
                                      label: rec.status,
                                      type: isPresent ? StatusType.present : StatusType.absent,
                                    ),
                                  ],
                                ),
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
    ),
          ],
        ),
      ),
    );
  }
}
