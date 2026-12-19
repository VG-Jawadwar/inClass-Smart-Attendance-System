import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../models/session_model.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';
import '../../widgets/profile_avatar_widget.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/floating_bottom_nav_bar.dart';
import 'create_session_screen.dart';
import 'faculty_live_session_screen.dart';
import 'faculty_reports_screen.dart';
import 'student_directory_screen.dart';
import '../shared/ai_assistant_screen.dart';
import '../shared/profile_screen.dart';

class FacultyDashboard extends StatefulWidget {
  const FacultyDashboard({super.key});

  @override
  State<FacultyDashboard> createState() => _FacultyDashboardState();
}

class _FacultyDashboardState extends State<FacultyDashboard> {
  int _currentIndex = 0;
  Timer? _statusSyncTimer;
  bool _isFetchingDb = false;

  @override
  void initState() {
    super.initState();
    MongoDbService.dbChangeVersion.addListener(_onDbChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDbData());
    _statusSyncTimer = Timer.periodic(const Duration(seconds: 10), (_) => _syncSessionStatuses());
  }

  @override
  void dispose() {
    _statusSyncTimer?.cancel();
    MongoDbService.dbChangeVersion.removeListener(_onDbChanged);
    super.dispose();
  }

  Future<void> _syncSessionStatuses() async {
    if (!mounted) return;
    final att = Provider.of<AttendanceProvider>(context, listen: false);
    final hasTransition = att.sessions.any((s) {
      final stored = s.status.trim().toLowerCase();
      return stored != 'closed' &&
          stored != 'cancelled' &&
          stored != s.calculatedStatus.name;
    });
    if (hasTransition) {
      setState(() {});
      await MongoDbService.syncSessionStatuses(att.sessions);
      await _loadDbData();
    }
  }

  void _onDbChanged() {
    if (mounted) {
      _loadDbData();
    }
  }

  Future<void> _loadDbData() async {
    if (_isFetchingDb) return;
    _isFetchingDb = true;
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final att = Provider.of<AttendanceProvider>(context, listen: false);
      final user = auth.currentUser;
      if (user == null) return;

      await Future.wait([
        att.loadSessionsByFaculty(user.facultyId ?? user.id, facultyUser: user),
        att.loadSubjects(),
      ]);
    } finally {
      _isFetchingDb = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final List<Widget> pages = [
      _FacultyHomeTab(
        onNavigateToTab: (idx) => setState(() => _currentIndex = idx),
      ),
      StudentDirectoryScreen(isActiveTab: _currentIndex == 1),
      FacultyLiveSessionScreen(isActiveTab: _currentIndex == 2),
      const AiAssistantScreen(),
      const ProfileScreen(),
    ];

    return DaydreamBackground(
      child: Scaffold(
        extendBody: true,
        backgroundColor: AppTheme.getBackground(context),
        body: AnimatedTabIndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        bottomNavigationBar: isKeyboardOpen
            ? null
            : FloatingBottomNavBar(
          currentIndex: _currentIndex,
          onTap: (idx) => setState(() => _currentIndex = idx),
          items: const [
            FloatingNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_outlined,
              label: "Home",
            ),
            FloatingNavItem(
              icon: Icons.people_outline_rounded,
              activeIcon: Icons.people_outline_rounded,
              label: "Students",
            ),
            FloatingNavItem(
              icon: Icons.sensors_outlined,
              activeIcon: Icons.sensors_outlined,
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

class _FacultyHomeTab extends StatelessWidget {
  final ValueChanged<int> onNavigateToTab;

  const _FacultyHomeTab({required this.onNavigateToTab});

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
    final dark = AppTheme.isDark(context);

    final sessions = att.sessions;
    final activeSessions = sessions.where((s) => s.calculatedStatus == SessionStatus.active).toList();
    final today = DateTime.now();
    final todaySessions = sessions.where((s) =>
        s.startTime.year == today.year &&
        s.startTime.month == today.month &&
        s.startTime.day == today.day).toList();

    final activeSession = activeSessions.isNotEmpty ? activeSessions.first : null;

    final avgAttStr = att.averageAttendancePercentage > 0
        ? "${att.averageAttendancePercentage.toStringAsFixed(0)}%"
        : "0%";

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () async {
          if (user != null) {
            await att.loadSessionsByFaculty(user.facultyId ?? user.id, facultyUser: user);
            await att.loadSubjects();
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 124),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Faculty Header with Dynamic Department & ID
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EyebrowHeadline(
                          eyebrow: _getGreeting().toUpperCase(),
                          title: user?.name.isNotEmpty == true ? user!.name : "Faculty Member",
                        ),
                        if (user?.designation?.isNotEmpty == true || user?.department?.isNotEmpty == true) ...[
                          const SizedBox(height: 6),
                          Text(
                            "${user?.designation ?? 'Faculty'} • ${user?.department ?? 'Engineering'}",
                            style: AppTheme.bodySm(context).copyWith(fontSize: 12.5),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ProfileAvatarWidget(
                        role: 'faculty',
                        userId: (user?.facultyId?.isNotEmpty == true)
                            ? user!.facultyId!
                            : (user?.id ?? ''),
                        fallbackName: user?.name ?? 'Faculty',
                        radius: 25,
                        accentColor: AppTheme.aiPurple,
                        onTap: () => onNavigateToTab(4),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.getGlassSurface(context, opacity: 0.55),
                          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                          border: Border.all(color: AppTheme.getBorder(context)),
                        ),
                        child: Text(
                          user?.facultyId ?? user?.id ?? "FACULTY",
                          style: AppTheme.monoCode(context).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Active Session Glass Banner (if session is currently ongoing)
              if (activeSession != null) ...[
                DaydreamEntrance(
                  index: 0,
                  child: CustomCard(
                    isGlass: true,
                    borderRadius: AppTheme.radiusXl,
                    padding: const EdgeInsets.all(22),
                    backgroundColor: AppTheme.presentGreen.withOpacity(dark ? 0.16 : 0.10),
                    borderColor: AppTheme.presentGreen.withOpacity(0.32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppTheme.presentGreen.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                                border: Border.all(color: AppTheme.presentGreen.withOpacity(0.30)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const PulsingLiveDot(
                                    color: AppTheme.presentGreen,
                                    size: 7,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    "LIVE SESSION",
                                    style: AppTheme.labelUppercase(context, color: AppTheme.presentGreen),
                                  ),
                                ],
                              ),
                            ),
                          Text(
                            activeSession.timeSlot,
                            style: AppTheme.labelMd(context).copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.presentGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        activeSession.subject.isNotEmpty ? activeSession.subject : "Lecture Session",
                        style: AppTheme.headlineMd(context).copyWith(fontSize: 20, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: GlassMetadataSubCard(
                              icon: Icons.school_outlined,
                              eyebrow: "CLASS",
                              value: "${activeSession.year} • Div ${activeSession.division}",
                              iconColor: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GlassMetadataSubCard(
                              icon: Icons.meeting_room_outlined,
                              eyebrow: "ROOM",
                              value: activeSession.room.isNotEmpty ? activeSession.room : "Room",
                              iconColor: AppTheme.presentGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      CustomButton(
                        text: "Open Live Attendance Monitor",
                        icon: Icons.sensors_outlined,
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FacultyLiveSessionScreen(session: activeSession),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 20),
              ],

              // Dynamic Dashboard Statistics (100% database driven)
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: "TODAY'S SESSIONS",
                      value: "${todaySessions.isNotEmpty ? todaySessions.length : 0}",
                      color: AppTheme.primary,
                      icon: Icons.today_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      title: "ACTIVE NOW",
                      value: "${activeSessions.length}",
                      color: AppTheme.presentGreen,
                      icon: Icons.sensors_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: "STUDENTS MANAGED",
                      value: "${att.totalStudentsManaged}",
                      color: AppTheme.aiPurple,
                      icon: Icons.groups_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      title: "AVG ATTENDANCE",
                      value: avgAttStr,
                      color: const Color(0xFF38BDF8),
                      icon: Icons.insights_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Text(
                "QUICK ACTIONS",
                style: AppTheme.labelUppercase(context),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GlassSecondaryTile(
                      icon: Icons.people_outline_rounded,
                      label: "Students",
                      iconColor: AppTheme.presentGreen,
                      onTap: () => onNavigateToTab(1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassSecondaryTile(
                      icon: Icons.add_location_alt_outlined,
                      label: "New Session",
                      iconColor: AppTheme.primary,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CreateSessionScreen()),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassSecondaryTile(
                      icon: Icons.analytics_outlined,
                      label: "Reports",
                      iconColor: AppTheme.aiPurple,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const FacultyReportsScreen()),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),

              // Teaching Sessions Schedule Section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    "TEACHING SESSIONS",
                    style: AppTheme.labelUppercase(context),
                  ),
                  Text(
                    "${sessions.length} session${sessions.length == 1 ? '' : 's'}",
                    style: AppTheme.bodySm(context).copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (sessions.isEmpty)
                CustomCard(
                  isGlass: true,
                  borderRadius: AppTheme.radiusXl,
                  padding: const EdgeInsets.all(28),
                  child: Center(
                    child: Column(
                      children: [
                        CategoryGradientCircle(
                          icon: Icons.event_note_outlined,
                          colors: [AppTheme.primary, AppTheme.aiPurple],
                          size: 56,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          "No Sessions Found",
                          style: AppTheme.headlineMd(context).copyWith(fontSize: 17, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Tap 'New Session' above to publish a classroom attendance session.",
                          textAlign: TextAlign.center,
                          style: AppTheme.bodySm(context),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...sessions.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final s = entry.value;
                  final st = s.calculatedStatus;
                  final chipType = st == SessionStatus.active
                      ? StatusType.active
                      : (st == SessionStatus.upcoming ? StatusType.upcoming : StatusType.expired);
                  final stLabel = st == SessionStatus.active
                      ? "Active"
                      : (st == SessionStatus.upcoming ? "Upcoming" : "Completed");
                  final catColors = st == SessionStatus.active
                      ? [AppTheme.presentGreen, const Color(0xFF06B6D4)]
                      : (st == SessionStatus.upcoming
                          ? [AppTheme.primary, AppTheme.aiPurple]
                          : [AppTheme.onSurfaceMuted, const Color(0xFF94A3B8)]);

                  return DaydreamEntrance(
                    index: idx.clamp(0, 8),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(16),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FacultyLiveSessionScreen(session: s),
                            ),
                          );
                        },
                        child: Row(
                          children: [
                            CategoryGradientCircle(
                              icon: st == SessionStatus.active ? Icons.sensors_outlined : Icons.menu_book_outlined,
                              colors: catColors,
                              size: 46,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.subject.isNotEmpty ? s.subject : 'Subject Session',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.bodyMd(context).copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    "${s.year.isNotEmpty ? s.year : 'SE'} ${s.branch.isNotEmpty ? s.branch : 'Computer'} • Div ${s.division.isNotEmpty ? s.division : 'A'} • ${s.room.isNotEmpty ? s.room : 'Room'}",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.bodySm(context).copyWith(fontSize: 12),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    s.timeSlot,
                                    style: AppTheme.labelMd(context).copyWith(
                                      fontSize: 11.5,
                                      color: AppTheme.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusChip(label: stLabel, type: chipType),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return CustomCard(
      isGlass: true,
      borderRadius: AppTheme.radiusLg,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.labelUppercase(context),
                ),
              ),
              Icon(icon, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final hasPct = value.endsWith('%');
              final numeric = int.tryParse(value.replaceAll('%', '').trim());
              if (numeric == null) {
                return Text(
                  value,
                  style: AppTheme.displayMd(context).copyWith(
                    fontSize: 30,
                    color: color,
                    fontWeight: FontWeight.w300,
                  ),
                );
              }
              return TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: numeric),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, val, _) {
                  return Text(
                    hasPct ? "$val%" : "$val",
                    style: AppTheme.displayMd(context).copyWith(
                      fontSize: 30,
                      color: color,
                      fontWeight: FontWeight.w300,
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
