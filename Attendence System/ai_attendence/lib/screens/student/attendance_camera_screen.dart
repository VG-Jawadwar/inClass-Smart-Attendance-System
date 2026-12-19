import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../config/app_theme.dart';
import '../../models/session_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/attendance_provider.dart';
import '../../services/device_binding_service.dart';
import '../../services/face_recognition_service.dart';
import '../../services/location_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/face_overlay_painter.dart';
import 'attendance_result_screen.dart';

class AttendanceCameraScreen extends StatefulWidget {
  final AttendanceSessionModel session;

  const AttendanceCameraScreen({super.key, required this.session});

  @override
  State<AttendanceCameraScreen> createState() => _AttendanceCameraScreenState();
}

class _AttendanceCameraScreenState extends State<AttendanceCameraScreen> {
  bool _isProcessing = false;
  bool _locationChecking = true;
  bool _locationSuccess = true;
  String _locationSubtitle = "Verifying GPS proximity...";
  bool _deviceSuccess = true;
  String _deviceSubtitle = "Device verified";
  File? _selectedImageFile;

  @override
  void initState() {
    super.initState();
    _performPreChecks();
  }

  Future<void> _performPreChecks() async {
    setState(() {
      _locationChecking = true;
      _locationSubtitle = "Verifying GPS proximity...";
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final student = auth.currentUser;

    // Check device binding
    bool deviceOk = true;
    if (student != null && student.isDeviceBound && (student.boundDeviceId != null && student.boundDeviceId!.isNotEmpty)) {
      deviceOk = await DeviceBindingService.isDeviceBound(student.boundDeviceId);
    }
    _deviceSuccess = deviceOk;
    _deviceSubtitle = deviceOk ? "Trusted hardware authenticated" : "Device not bound to student";

    // Check location
    try {
      final loc = await LocationService.getCurrentLocation();
      if (!mounted) return;
      if (loc.isSuccess && loc.latitude != null && loc.longitude != null) {
        final dist = LocationService.calculateDistanceMeters(
          loc.latitude!,
          loc.longitude!,
          widget.session.latitude,
          widget.session.longitude,
        );
        final inRange = dist <= widget.session.allowedRadiusMeters;
        setState(() {
          _locationChecking = false;
          _locationSuccess = inRange;
          _locationSubtitle = inRange
              ? "Within classroom boundary (~${dist.toStringAsFixed(0)}m)"
              : "Outside classroom (~${dist.toStringAsFixed(0)}m / ${widget.session.allowedRadiusMeters.toInt()}m max)";
        });
      } else {
        setState(() {
          _locationChecking = false;
          _locationSuccess = false;
          _locationSubtitle = loc.errorMessage.isNotEmpty ? loc.errorMessage : "Location check failed";
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locationChecking = false;
        _locationSuccess = false;
        _locationSubtitle = "Location unavailable. Tap to retry.";
      });
    }
  }

  /// Pick image from camera
  Future<void> _pickImageFromCamera() async {
    final File? file = await FaceRecognitionService.pickImage(ImageSource.camera);
    if (file != null) {
      final res = await FaceRecognitionService.validateFaceImage(file);
      if (res.isValid) {
        setState(() {
          _selectedImageFile = file;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.message), backgroundColor: AppTheme.absentRed),
          );
        }
      }
    }
  }

  /// Pick image from gallery fallback
  Future<void> _pickImageFromGallery() async {
    final File? file = await FaceRecognitionService.pickImage(ImageSource.gallery);
    if (file != null) {
      final res = await FaceRecognitionService.validateFaceImage(file);
      if (res.isValid) {
        setState(() {
          _selectedImageFile = file;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res.message), backgroundColor: AppTheme.absentRed),
          );
        }
      }
    }
  }

  void _onCaptureFaceAndVerify() async {
    if (_selectedImageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please capture or select a face photo first."),
          backgroundColor: AppTheme.warningOrange,
        ),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final att = Provider.of<AttendanceProvider>(context, listen: false);

    final result = await att.verifyAndMarkAttendance(
      session: widget.session,
      student: auth.currentUser!,
      imageFile: _selectedImageFile,
    );

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => AttendanceResultScreen(
            result: result,
            session: widget.session,
            studentName: auth.currentUser?.name ?? "Student",
            rollNumber: auth.currentUser?.rollNumber ?? auth.currentUser?.studentId ?? auth.currentUser?.id ?? "--",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final student = auth.currentUser;
    final isDark = AppTheme.isDark(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            DaydreamTopBar(
              eyebrow: "Biometric Check-In",
              title: "Verification",
              actions: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.getStatusPresentBg(context),
                    borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                    border: Border.all(color: AppTheme.presentGreen.withOpacity(0.30)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppTheme.presentGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.session.room.isNotEmpty ? widget.session.room : "Class",
                        style: AppTheme.captionStyle(context, color: AppTheme.presentGreen),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 14, AppTheme.gutter, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
              // 1. Sleek Glassmorphic Pre-verification Status Card
              CustomCard(
                isGlass: true,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header with Session Info
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryBlue.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                          ),
                          child: const Icon(Icons.school_rounded, color: AppTheme.primaryBlue, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.session.subject,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.getTextPrimary(context),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Branch: ${widget.session.branch} • Div ${widget.session.division}",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.getTextSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: AppTheme.getBorder(context).withOpacity(0.3)),
                    const SizedBox(height: 10),

                    // Verification Checklist
                    _CheckRow(
                      icon: Icons.person_rounded,
                      title: student?.name ?? "Student Authenticated",
                      subtitle: "Roll: ${student?.rollNumber ?? student?.studentId ?? '--'}",
                      isPassed: true,
                    ),
                    _CheckRow(
                      icon: Icons.access_time_filled_rounded,
                      title: "Session Live & Active",
                      subtitle: "${widget.session.room} • Faculty In-Charge",
                      isPassed: true,
                    ),
                    _CheckRow(
                      icon: Icons.location_on_rounded,
                      title: "Classroom Proximity",
                      subtitle: _locationSubtitle,
                      isPassed: _locationSuccess,
                      isLoading: _locationChecking,
                      onRetry: _performPreChecks,
                    ),
                    _CheckRow(
                      icon: Icons.phone_android_rounded,
                      title: "Trusted Device",
                      subtitle: _deviceSubtitle,
                      isPassed: _deviceSuccess,
                    ),
                    _CheckRow(
                      icon: Icons.face_rounded,
                      title: _selectedImageFile != null ? "Face Photo Ready" : "Face Photo Required",
                      subtitle: _selectedImageFile != null ? "Ready for biometric match" : "Take a selfie to continue",
                      isPassed: _selectedImageFile != null,
                      isPending: _selectedImageFile == null,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Camera Viewfinder or Face Preview
              Container(
                height: 280,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                  border: Border.all(
                    color: _selectedImageFile != null
                        ? AppTheme.presentGreen.withOpacity(0.6)
                        : (isDark ? Colors.white.withOpacity(0.12) : AppTheme.primaryBlue.withOpacity(0.3)),
                    width: _selectedImageFile != null ? 2.0 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _selectedImageFile != null
                          ? AppTheme.presentGreen.withOpacity(0.15)
                          : (isDark ? Colors.black.withOpacity(0.3) : AppTheme.primaryBlue.withOpacity(0.08)),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge - 2),
                  child: Stack(
                    alignment: Alignment.center,
                    fit: StackFit.expand,
                    children: [
                      if (_selectedImageFile != null) ...[
                        Image.file(
                          _selectedImageFile!,
                          fit: BoxFit.cover,
                        ),
                        // Dark scrim at bottom
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            height: 70,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.black.withOpacity(0.75),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Top badge: Face photo captured
                        Positioned(
                          top: 14,
                          left: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.65),
                              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                              border: Border.all(color: AppTheme.presentGreen.withOpacity(0.8)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_rounded, color: AppTheme.presentGreen, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  "Face Photo Ready",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Retake button
                        Positioned(
                          top: 14,
                          right: 14,
                          child: Material(
                            color: Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                              onTap: _isProcessing
                                  ? null
                                  : () {
                                      setState(() {
                                        _selectedImageFile = null;
                                      });
                                    },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.refresh_rounded, color: Colors.white.withOpacity(0.9), size: 16),
                                    const SizedBox(width: 4),
                                    const Text(
                                      "Retake",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        // Dark Glass Biometric Viewfinder
                        Container(
                          color: isDark ? const Color(0xFF0F172A).withOpacity(0.7) : const Color(0xFF1E293B),
                        ),
                        CustomPaint(
                          size: Size.infinite,
                          painter: FaceOverlayPainter(
                            isDetected: false,
                            directionInstruction: "Center Face",
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppTheme.primaryBlue.withOpacity(0.12),
                                  border: Border.all(
                                    color: AppTheme.primaryBlue.withOpacity(0.35),
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.face_retouching_natural_rounded,
                                  size: 38,
                                  color: AppTheme.primaryBlue,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _isProcessing ? "Processing biometric..." : "Position your face in the oval",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Ensure clear lighting without masks or sunglasses",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.65),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 3. Camera / Gallery Action Buttons
              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      text: "Take Selfie",
                      icon: Icons.camera_alt_outlined,
                      height: 52,
                      onPressed: _isProcessing ? null : _pickImageFromCamera,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomButton(
                      text: "Gallery",
                      icon: Icons.photo_library_outlined,
                      isSecondary: true,
                      height: 52,
                      onPressed: _isProcessing ? null : _pickImageFromGallery,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // 4. Verify & Submit Attendance
              CustomButton(
                text: _selectedImageFile != null ? "Verify & Submit Attendance" : "Capture Face to Submit",
                icon: Icons.verified_user_outlined,
                isLoading: _isProcessing,
                onPressed: _isProcessing ? null : _onCaptureFaceAndVerify,
              ),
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
}

class _CheckRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool isPassed;
  final bool isPending;
  final bool isLoading;
  final VoidCallback? onRetry;

  const _CheckRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.isPassed,
    this.isPending = false,
    this.isLoading = false,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    Color badgeColor;
    Widget statusWidget;

    if (isLoading) {
      badgeColor = AppTheme.primaryBlue;
      statusWidget = const SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryBlue),
      );
    } else if (isPassed) {
      badgeColor = AppTheme.presentGreen;
      statusWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppTheme.presentGreen.withOpacity(0.12),
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_rounded, color: AppTheme.presentGreen, size: 13),
            SizedBox(width: 4),
            Text(
              "Verified",
              style: TextStyle(
                color: AppTheme.presentGreen,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    } else if (isPending) {
      badgeColor = AppTheme.primaryBlue;
      statusWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: AppTheme.primaryBlue.withOpacity(0.12),
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
        child: const Text(
          "Required",
          style: TextStyle(
            color: AppTheme.primaryBlue,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    } else {
      badgeColor = AppTheme.absentRed;
      statusWidget = onRetry != null
          ? InkWell(
              onTap: onRetry,
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.absentRed.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh_rounded, color: AppTheme.absentRed, size: 13),
                    SizedBox(width: 4),
                    Text(
                      "Retry",
                      style: TextStyle(
                        color: AppTheme.absentRed,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.absentRed.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              ),
              child: const Text(
                "Failed",
                style: TextStyle(
                  color: AppTheme.absentRed,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: badgeColor.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: badgeColor, size: 15),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.getTextPrimary(context),
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 11,
                      color: isPassed
                          ? AppTheme.getTextSecondary(context)
                          : (isPending ? AppTheme.getTextSecondary(context) : AppTheme.absentRed),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          statusWidget,
        ],
      ),
    );
  }
}
