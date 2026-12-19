import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/status_chip.dart';
import 'faculty_dashboard.dart';

class SessionScheduleReviewScreen extends StatefulWidget {
  final List<Map<String, dynamic>> sessions;

  const SessionScheduleReviewScreen({super.key, required this.sessions});

  @override
  State<SessionScheduleReviewScreen> createState() =>
      _SessionScheduleReviewScreenState();
}

class _SessionScheduleReviewScreenState
    extends State<SessionScheduleReviewScreen> {
  bool _isPublishing = false;

  void _onPublishSchedule() async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.getSurface(context),
        title: Text(
          "Publish Today's Sessions?",
          style: TextStyle(
              color: AppTheme.getTextPrimary(context),
              fontWeight: FontWeight.bold),
        ),
        content: Text(
          "Are you sure you want to publish ${widget.sessions.length} attendance session(s) to the database? They will immediately be visible to registered students.",
          style: TextStyle(color: AppTheme.getTextSecondary(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancel",
                style: TextStyle(color: AppTheme.getTextSecondary(context))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.aiPurple,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() {
                _isPublishing = true;
              });

              final auth = Provider.of<AuthProvider>(context, listen: false);
              final att =
                  Provider.of<AttendanceProvider>(context, listen: false);
              final faculty = auth.currentUser;

              final fId = faculty?.facultyId ?? faculty?.id ?? "FAC-UNKNOWN";
              final fName = faculty?.name ?? "Faculty In-Charge";

              int successCount = 0;
              try {
                for (var sess in widget.sessions) {
                  final ok = await att
                      .createAttendanceSession(
                        facultyId: fId,
                        facultyName: fName,
                        subject: sess['subject'],
                        subjectId: sess['subjectId'],
                        branch: sess['branch'],
                        year: sess['year'],
                        division: sess['division'],
                        room: sess['room'],
                        startTime: sess['startTime'],
                        endTime: sess['endTime'],
                        allowedRadiusMeters: sess['allowedRadius'] ?? 100.0,
                        latitude: sess['latitude'] ?? 0.0,
                        longitude: sess['longitude'] ?? 0.0,
                        accuracy: sess['accuracy'] ?? 10.0,
                      )
                      .timeout(const Duration(seconds: 20),
                          onTimeout: () => false);
                  if (ok) successCount++;
                }
              } catch (e) {
                debugPrint('[SessionScheduleReview] publish error: $e');
              } finally {
                if (mounted) {
                  setState(() {
                    _isPublishing = false;
                  });
                }
              }

              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    successCount > 0
                        ? "$successCount session(s) published successfully to database. ✓"
                        : "Unable to confirm publish. Please check your dashboard.",
                  ),
                  backgroundColor: successCount > 0
                      ? AppTheme.presentGreen
                      : AppTheme.warningOrange,
                  behavior: SnackBarBehavior.floating,
                ),
              );

              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const FacultyDashboard()),
                (route) => false,
              );
            },
            child: const Text("Confirm & Publish"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const DaydreamTopBar(
                eyebrow: "SCHEDULE CONFIRMATION",
                title: "Review Schedule",
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EyebrowHeadline(
                        eyebrow: "${widget.sessions.length} DRAFT SESSION${widget.sessions.length == 1 ? '' : 'S'}",
                        title: "Ready to Publish",
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: ListView.builder(
                          itemCount: widget.sessions.length,
                          itemBuilder: (ctx, idx) {
                            final item = widget.sessions[idx];
                            final startStr =
                                DateFormat('hh:mm a').format(item['startTime']);
                            final endStr =
                                DateFormat('hh:mm a').format(item['endTime']);

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: CustomCard(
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
                                          child: Row(
                                            children: [
                                              CategoryGradientCircle(
                                                icon: Icons.event_available_outlined,
                                                colors: [AppTheme.primary, AppTheme.aiPurple],
                                                size: 40,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      "SESSION ${idx + 1}",
                                                      style: AppTheme.labelUppercase(context, color: AppTheme.primary),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      "${item['subject']}",
                                                      style: AppTheme.bodyMd(context).copyWith(fontWeight: FontWeight.w600),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const StatusChip(label: "GPS Ready", type: StatusType.present),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      "${item['year']} ${item['branch']} • Division ${item['division']}",
                                      style: AppTheme.bodySm(context).copyWith(fontSize: 13),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: GlassMetadataSubCard(
                                            icon: Icons.schedule_outlined,
                                            eyebrow: "TIME SLOT",
                                            value: "$startStr – $endStr",
                                            iconColor: AppTheme.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: GlassMetadataSubCard(
                                            icon: Icons.meeting_room_outlined,
                                            eyebrow: "ROOM",
                                            value: "${item['room']} (${(item['allowedRadius'] as num).toInt()}m)",
                                            iconColor: AppTheme.presentGreen,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      CustomButton(
                        text: "Confirm & Publish Schedule",
                        icon: Icons.cloud_upload_outlined,
                        isAiStyle: true,
                        isLoading: _isPublishing,
                        onPressed: _isPublishing ? null : _onPublishSchedule,
                      ),
                      const SizedBox(height: 12),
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
