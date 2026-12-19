import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../models/session_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import 'attendance_camera_screen.dart';
import 'student_dashboard.dart';

class AttendanceResultScreen extends StatelessWidget {
  final Map<String, dynamic> result;
  final AttendanceSessionModel session;
  final String studentName;
  final String rollNumber;

  const AttendanceResultScreen({
    super.key,
    required this.result,
    required this.session,
    required this.studentName,
    required this.rollNumber,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSuccess = result['success'] == true;
    final double? confidence = (result['confidence'] as num?)?.toDouble();
    final String errorMsg =
        result['message'] ?? "Attendance verification failed.";

    final now = DateTime.now();
    final dateStr = DateFormat('dd MMMM yyyy').format(now);
    final timeStr = DateFormat('hh:mm a').format(now);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.gutter, vertical: 24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 16),

                // Status Emblem
                CategoryGradientCircle(
                  icon: isSuccess ? Icons.check_rounded : Icons.close_rounded,
                  colors: isSuccess
                      ? const [Color(0xFF5AD09B), Color(0xFF2E9E72)]
                      : const [Color(0xFFF39CA5), Color(0xFFE97B86)],
                  size: 84,
                ),
                const SizedBox(height: 24),

                EyebrowHeadline(
                  eyebrow: isSuccess ? "Verified" : "Attention",
                  title:
                      isSuccess ? "Attendance Marked" : "Verification Failed",
                  alignment: CrossAxisAlignment.center,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    isSuccess
                        ? "Your identity, classroom geofence, and device integrity were verified."
                        : errorMsg,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: isSuccess
                          ? AppTheme.getTextSecondary(context)
                          : AppTheme.absentRed,
                    ),
                  ),
                ),
                const SizedBox(height: 28),

                // Result Details Card with Frosted Glass
                CustomCard(
                  isGlass: true,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _ResultRow(label: "Subject", value: session.subject),
                      _buildDivider(context),
                      _ResultRow(
                          label: "Classroom",
                          value: session.room.isNotEmpty
                              ? session.room
                              : "Assigned Room"),
                      _buildDivider(context),
                      _ResultRow(label: "Date", value: dateStr),
                      _buildDivider(context),
                      _ResultRow(label: "Time", value: timeStr),
                      _buildDivider(context),
                      _ResultRow(label: "Student Name", value: studentName),
                      _buildDivider(context),
                      _ResultRow(label: "Roll Number", value: rollNumber),
                      _buildDivider(context),
                      _ResultRow(
                        label: "Face Recognition",
                        value: isSuccess
                            ? (confidence != null
                                ? "${confidence.toStringAsFixed(1)}% Match"
                                : "Verified ✓")
                            : "Unverified ✗",
                        isSuccessValue: isSuccess,
                      ),
                      _buildDivider(context),
                      _ResultRow(
                        label: "Classroom Location",
                        value: isSuccess ? "Verified ✓" : "Unverified ✗",
                        isSuccessValue: isSuccess,
                      ),
                      _buildDivider(context),
                      _ResultRow(
                        label: "Trusted Device",
                        value: isSuccess ? "Verified ✓" : "Unverified ✗",
                        isSuccessValue: isSuccess,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Action Buttons
                CustomButton(
                  text: isSuccess ? "Done" : "Try Again",
                  icon: isSuccess
                      ? Icons.done_all_rounded
                      : Icons.refresh_rounded,
                  onPressed: () {
                    if (isSuccess) {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                            builder: (_) => const StudentDashboard()),
                        (route) => false,
                      );
                    } else {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (_) =>
                              AttendanceCameraScreen(session: session),
                        ),
                      );
                    }
                  },
                ),

                if (!isSuccess) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                            builder: (_) => const StudentDashboard()),
                        (route) => false,
                      );
                    },
                    child: Text(
                      "Back to Dashboard",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.getTextSecondary(context),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Divider(
      height: 18,
      thickness: 1,
      color: AppTheme.getBorder(context).withOpacity(0.25),
    );
  }
}

class _ResultRow extends StatelessWidget {
  final String label;
  final String value;
  final bool? isSuccessValue;

  const _ResultRow({
    required this.label,
    required this.value,
    this.isSuccessValue,
  });

  @override
  Widget build(BuildContext context) {
    Color valueColor;
    if (isSuccessValue == true) {
      valueColor = AppTheme.presentGreen;
    } else if (isSuccessValue == false) {
      valueColor = AppTheme.absentRed;
    } else {
      valueColor = AppTheme.getTextPrimary(context);
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.getTextSecondary(context),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}
