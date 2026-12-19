import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../models/session_model.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/daydream_animations.dart';
import 'attendance_camera_screen.dart';

class MarkAttendanceScreen extends StatefulWidget {
  const MarkAttendanceScreen({super.key});

  @override
  State<MarkAttendanceScreen> createState() => _MarkAttendanceScreenState();
}

class _MarkAttendanceScreenState extends State<MarkAttendanceScreen> {
  Timer? _lifecycleTimer;

  @override
  void initState() {
    super.initState();
    // Real-time lifecycle refresh: recalculates session status every 10 seconds
    _lifecycleTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _lifecycleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final att = Provider.of<AttendanceProvider>(context);

    final user = auth.currentUser;
    // Filter sessions strictly matching student's year, division, and department
    final eligibleSessions = att.sessions.where((s) {
      return s.isEligibleForStudent(
        studentYear: user?.year,
        studentBranch: user?.department ?? user?.course,
        studentDivision: user?.division,
      );
    }).toList();

    // Sort: Active first, then Upcoming, then Expired / Closed
    eligibleSessions.sort((a, b) {
      final aActive = a.calculatedStatus == SessionStatus.active
          ? 0
          : (a.calculatedStatus == SessionStatus.upcoming ? 1 : 2);
      final bActive = b.calculatedStatus == SessionStatus.active
          ? 0
          : (b.calculatedStatus == SessionStatus.upcoming ? 1 : 2);
      return aActive.compareTo(bActive);
    });

    final classInfo = [
      if (user?.year != null && user!.year!.isNotEmpty) user.year!,
      if (user?.department != null && user!.department!.isNotEmpty)
        user.department!,
      if (user?.division != null && user!.division!.isNotEmpty)
        "Div ${user.division!}",
    ].join(' • ');

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            DaydreamTopBar(
              eyebrow: classInfo.isNotEmpty ? classInfo : "Classroom",
              title: "Class Sessions",
              showBack: false,
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppTheme.primary,
                onRefresh: () async {
                  if (user != null) {
                    await att.loadAllStudentData(user);
                  }
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 18, AppTheme.gutter, 124),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowHeadline(
                        eyebrow: "Schedule",
                        title: "Attendance Sessions",
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "Select an active classroom session to begin identity & location verification.",
                        style: AppTheme.bodySm(context),
                      ),
                      const SizedBox(height: 20),

                if (att.isLoading && !att.isDbLoaded)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: DaydreamPulseLoader(
                      message: "Loading sessions...",
                    ),
                  )
                else if (eligibleSessions.isEmpty)
                  CustomCard(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.event_busy_rounded,
                              size: 48,
                              color: AppTheme.getTextSecondary(context)),
                          const SizedBox(height: 12),
                          Text(
                            "No Sessions Published",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.getTextPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "There are currently no attendance sessions scheduled or active for your class.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.getTextSecondary(context)),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...eligibleSessions.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final session = entry.value;
                    final status = session.calculatedStatus;
                    final isActive = status == SessionStatus.active;
                    final isUpcoming = status == SessionStatus.upcoming;

                    StatusType chipType;
                    String statusLabel;

                    switch (status) {
                      case SessionStatus.active:
                        chipType = StatusType.active;
                        statusLabel = "Active Now";
                        break;
                      case SessionStatus.upcoming:
                        chipType = StatusType.upcoming;
                        statusLabel = "Upcoming";
                        break;
                      case SessionStatus.expired:
                        chipType = StatusType.expired;
                        statusLabel = "Expired";
                        break;
                      case SessionStatus.closed:
                        chipType = StatusType.expired;
                        statusLabel = "Closed";
                        break;
                    }

                    final isAlreadyMarked = att.studentRecords.any((r) =>
                        r.sessionId == session.sessionId &&
                        r.status.toLowerCase() == 'present');

                    return DaydreamEntrance(
                      index: idx.clamp(0, 8),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 18.0),
                        child: CustomCard(
                        padding: const EdgeInsets.all(AppTheme.cardPadding),
                        borderColor: isActive
                            ? AppTheme.primary.withOpacity(0.45)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    session.subject,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.headlineMd(context),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusChip(label: statusLabel, type: chipType),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: GlassMetadataSubCard(
                                    icon: Icons.access_time_rounded,
                                    eyebrow: "Time Slot",
                                    value: session.timeSlot,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: GlassMetadataSubCard(
                                    icon: Icons.room_outlined,
                                    eyebrow: "Room",
                                    value: session.room,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _DetailRow(
                              icon: Icons.person_outline_rounded,
                              text: session.facultyName.isNotEmpty
                                  ? "Faculty: ${session.facultyName}"
                                  : (session.facultyId.isNotEmpty
                                      ? "Faculty: ${session.facultyId}"
                                      : "Faculty In-Charge"),
                            ),
                            const SizedBox(height: 5),
                            _DetailRow(
                              icon: Icons.radar_rounded,
                              text:
                                  "Allowed GPS Radius: ${session.allowedRadiusMeters.toInt()}m",
                            ),
                            const SizedBox(height: 18),

                            // Mark Attendance Button respects Session Lifecycle & Marked Status
                            if (isActive) ...[
                              if (isAlreadyMarked)
                                const CustomButton(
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
                                        builder: (_) => AttendanceCameraScreen(
                                            session: session),
                                      ),
                                    );
                                    if (user != null && context.mounted) {
                                      await att.loadAllStudentData(user);
                                    }
                                  },
                                ),
                            ] else if (isUpcoming)
                              CustomButton(
                                text: "Starts at ${_formatTime(session.startTime)}",
                                icon: Icons.schedule_rounded,
                                onPressed: null,
                              )
                            else
                              const CustomButton(
                                text: "Session Expired",
                                icon: Icons.timer_off_outlined,
                                onPressed: null,
                              ),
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
      ),
          ],
        ),
      ),
    );
  }

  static String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return "$hour:$minute $ampm";
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DetailRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.getTextSecondary(context)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
                fontSize: 13, color: AppTheme.getTextSecondary(context)),
          ),
        ),
      ],
    );
  }
}
