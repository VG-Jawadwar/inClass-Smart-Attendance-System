import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/attendance_chart.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/floating_bottom_nav_bar.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';
import '../../widgets/profile_avatar_widget.dart';
import 'mark_attendance_screen.dart';
import 'attendance_history_screen.dart';
import 'attendance_camera_screen.dart';
import '../shared/ai_assistant_screen.dart';
import '../shared/profile_screen.dart';

class StudentDashboard extends StatefulWidget {
  const StudentDashboard({super.key});

  @override
  State<StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<StudentDashboard> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final att = Provider.of<AttendanceProvider>(context, listen: false);
    final user = await auth.refreshCurrentUser() ?? auth.currentUser;
    if (user != null) {
      await att.loadAllStudentData(user);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final List<Widget> pages = [
      _StudentHomeTab(onNavigateToTab: (index) {
        setState(() {
          _currentIndex = index;
        });
      }),
      const MarkAttendanceScreen(),
      const AiAssistantScreen(),
      const ProfileScreen(),
    ];

    return DaydreamBackground(
      child: Scaffold(
        extendBody: true,
        backgroundColor: Colors.transparent,
        body: AnimatedTabIndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: isKeyboardOpen
            ? null
            : FloatingBottomNavBar(
          currentIndex: _currentIndex,
          onTap: (idx) {
            setState(() {
              _currentIndex = idx;
            });
          },
          items: const [
            FloatingNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_outlined,
              label: "Home",
            ),
            FloatingNavItem(
              icon: Icons.qr_code_scanner_outlined,
              activeIcon: Icons.qr_code_scanner_outlined,
              label: "Sessions",
            ),
            FloatingNavItem(
              icon: Icons.auto_awesome_outlined,
              activeIcon: Icons.auto_awesome_outlined,
              label: "Koko",
            ),
            FloatingNavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_outline_rounded,
              label: "Profile",
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentHomeTab extends StatelessWidget {
  final ValueChanged<int> onNavigateToTab;

  const _StudentHomeTab({required this.onNavigateToTab});

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Good Morning,";
    if (hour < 17) return "Good Afternoon,";
    return "Good Evening,";
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final att = Provider.of<AttendanceProvider>(context);
    final user = auth.currentUser;

    final overall = att.overallAttendancePercentage;
    final present = att.presentCount;
    final absent = att.absentCount;
    final total = att.totalConductedClasses;
    final subjectList = att.subjectAttendanceList;
    final eligibleSessions = att.getEligibleSessionsForStudent(user);
    final activeSession = eligibleSessions.isNotEmpty ? eligibleSessions.first : null;
    final recentRecords = att.studentRecords.take(3).toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppTheme.primaryBlue,
        onRefresh: () async {
          final freshUser = await auth.refreshCurrentUser() ?? user;
          if (freshUser != null) {
            await att.loadAllStudentData(freshUser);
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 20, AppTheme.gutter, 124),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Editorial Header with Glass Avatar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: EyebrowHeadline(
                      eyebrow: _getGreeting(),
                      title: user?.name ?? "Student",
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ProfileAvatarWidget(
                        role: 'student',
                        userId: (user?.id.isNotEmpty == true)
                            ? user!.id
                            : (user?.studentId ?? user?.rollNumber ?? ''),
                        fallbackName: user?.name ?? 'Student',
                        radius: 25,
                        onTap: () => onNavigateToTab(3),
                      ),
                      if (user?.rollNumber != null || user?.year != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.getGlassSurface(context, opacity: 0.55),
                            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                            border: Border.all(color: AppTheme.getBorder(context)),
                          ),
                          child: Text(
                            "${user?.year ?? ''}${user?.division != null ? '-${user!.division}' : ''} • #${user?.rollNumber ?? '--'}",
                            style: AppTheme.captionStyle(context, color: AppTheme.primary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // Error State with Retry
              if (att.errorMessage != null && !att.isDbLoaded) ...[
                CustomCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const Icon(Icons.wifi_off_rounded, size: 40, color: AppTheme.absentRed),
                      const SizedBox(height: 10),
                      Text(
                        att.errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.getTextSecondary(context),
                        ),
                      ),
                      const SizedBox(height: 14),
                      CustomButton(
                        text: "Retry",
                        icon: Icons.refresh_rounded,
                        onPressed: () {
                          if (user != null) att.loadAllStudentData(user);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Loading State (Breathing glass pulse loader)
              if (att.isLoading && !att.isDbLoaded)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: DaydreamPulseLoader(
                    message: "Loading attendance data...",
                  ),
                )
              else ...[
                // 2. Overall Attendance Glass Card
                DaydreamEntrance(
                  index: 0,
                  child: CustomCard(
                  padding: const EdgeInsets.all(AppTheme.cardPadding),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          AttendanceChart(
                            percentage: overall,
                            presentCount: present,
                            absentCount: absent,
                            totalClasses: total,
                            size: 108,
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      "OVERVIEW",
                                      style: AppTheme.labelUppercase(context),
                                    ),
                                    StatusChip(
                                      label: overall >= 85
                                          ? "Good"
                                          : (overall >= 75 ? "Warning" : "Low"),
                                      type: overall >= 85
                                          ? StatusType.present
                                          : (overall >= 75 ? StatusType.warning : StatusType.absent),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Attendance",
                                  style: AppTheme.headlineMd(context),
                                ),
                                const SizedBox(height: 12),
                                _StatRow(
                                  label: "Present",
                                  count: "$present sessions",
                                  color: AppTheme.presentGreen,
                                ),
                                const SizedBox(height: 6),
                                _StatRow(
                                  label: "Absent",
                                  count: "$absent sessions",
                                  color: AppTheme.absentRed,
                                ),
                                const SizedBox(height: 6),
                                _StatRow(
                                  label: "Conducted",
                                  count: "$total sessions",
                                  color: AppTheme.primary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 24),

                // 3. Today's Active Session Banner
                if (activeSession != null) ...[
                  DaydreamEntrance(
                    index: 1,
                    child: CustomCard(
                    padding: const EdgeInsets.all(AppTheme.cardPadding),
                    borderColor: AppTheme.primary.withOpacity(0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "ACTIVE SESSION NOW",
                              style: AppTheme.labelUppercase(context, color: AppTheme.primary),
                            ),
                            const StatusChip(label: "Live", type: StatusType.active),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          activeSession.subject,
                          style: AppTheme.displayMd(context).copyWith(fontSize: 24),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: GlassMetadataSubCard(
                                icon: Icons.access_time_rounded,
                                eyebrow: "Time Slot",
                                value: activeSession.timeSlot,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: GlassMetadataSubCard(
                                icon: Icons.room_outlined,
                                eyebrow: "Classroom",
                                value: activeSession.room.isNotEmpty ? activeSession.room : "Hall",
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        if (att.studentRecords.any((r) =>
                            r.sessionId == activeSession.sessionId &&
                            r.status.toLowerCase() == 'present'))
                          CustomButton(
                            text: "Attendance Marked ✓",
                            icon: Icons.check_circle_outline_rounded,
                            onPressed: null,
                          )
                        else
                          CustomButton(
                            text: "Mark Attendance",
                            icon: Icons.camera_alt_outlined,
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AttendanceCameraScreen(session: activeSession),
                                ),
                              );
                              if (user != null && context.mounted) {
                                await att.loadAllStudentData(user);
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                  ),
                  const SizedBox(height: 28),
                ],

                // 4. Quick Actions
                DaydreamEntrance(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("SHORTCUTS", style: AppTheme.labelUppercase(context)),
                      const SizedBox(height: 4),
                      Text("Quick Actions", style: AppTheme.headlineMd(context)),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: GlassSecondaryTile(
                              icon: Icons.camera_alt_outlined,
                              label: "Mark\nAttendance",
                              onTap: () => onNavigateToTab(1),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GlassSecondaryTile(
                              icon: Icons.history_rounded,
                              label: "Attendance\nHistory",
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const AttendanceHistoryScreen()),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GlassSecondaryTile(
                              icon: Icons.auto_awesome_outlined,
                              label: "Ask\nKoko",
                              onTap: () => onNavigateToTab(2),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // 5. Subject-Wise Attendance
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("COURSES", style: AppTheme.labelUppercase(context)),
                        const SizedBox(height: 2),
                        Text("Subject Attendance", style: AppTheme.headlineMd(context)),
                      ],
                    ),
                    GlassTextPill(
                      label: "See all",
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const AttendanceHistoryScreen()),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (subjectList.isEmpty)
                  CustomCard(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.school_outlined, size: 36, color: AppTheme.getTextSecondary(context)),
                          const SizedBox(height: 8),
                          Text(
                            "No Enrolled Subjects Recorded",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.getTextPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            "Subject-wise attendance will update dynamically as classroom sessions are conducted.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.getTextSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...subjectList.map((sub) {
                    final pct = sub.attendancePercentage;
                    final stType = pct >= 85.0
                        ? StatusType.present
                        : (pct >= 75.0 ? StatusType.warning : StatusType.absent);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14.0),
                      child: CustomCard(
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const CategoryGradientCircle(
                              icon: Icons.menu_book_outlined,
                              size: 42,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sub.subjectName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.labelMd(context).copyWith(fontSize: 14),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    "${sub.present}/${sub.total} classes • ${sub.subjectCode}",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.bodySm(context),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  "${pct.toStringAsFixed(0)}%",
                                  style: AppTheme.headlineMd(context),
                                ),
                                const SizedBox(height: 4),
                                StatusChip(
                                  label: pct >= 85 ? "Good" : (pct >= 75 ? "Warning" : "Low"),
                                  type: stType,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 24),

                // 6. Recent Attendance Activity
                if (recentRecords.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("ACTIVITY", style: AppTheme.labelUppercase(context)),
                          const SizedBox(height: 2),
                          Text("Recent Attendance", style: AppTheme.headlineMd(context)),
                        ],
                      ),
                      GlassTextPill(
                        label: "View All",
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AttendanceHistoryScreen()),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...recentRecords.map((rec) {
                    final dateStr = DateFormat('dd MMM yyyy').format(rec.timestamp);
                    final isPresent = rec.status.toLowerCase() == 'present';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: CustomCard(
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CategoryGradientCircle(
                              icon: isPresent ? Icons.check_rounded : Icons.close_rounded,
                              colors: isPresent
                                  ? const [Color(0xFF5AD09B), Color(0xFF2E9E72)]
                                  : const [Color(0xFFF39CA5), Color(0xFFE97B86)],
                              size: 40,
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
                                    style: AppTheme.labelMd(context).copyWith(fontSize: 14),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    "$dateStr • ${rec.sessionId}",
                                    style: AppTheme.bodySm(context),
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
                    );
                  }),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String count;
  final Color color;

  const _StatRow({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: "$label: ",
              style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondary(context)),
              children: [
                TextSpan(
                  text: count,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimary(context),
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
