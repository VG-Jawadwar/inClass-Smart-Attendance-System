import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/face_overlay_painter.dart';
import '../../services/face_recognition_service.dart';

class FaceRegistrationScreen extends StatefulWidget {
  final List<File?>? initialFiles;
  final int initialIndex;

  const FaceRegistrationScreen({
    super.key,
    this.initialFiles,
    this.initialIndex = 0,
  });

  @override
  State<FaceRegistrationScreen> createState() => _FaceRegistrationScreenState();
}

class _FaceRegistrationScreenState extends State<FaceRegistrationScreen> {
  late int _currentDirectionIndex;
  bool _isCapturing = false;

  final List<String> _directions = [
    "Look Straight (Front)",
    "Slowly Turn Face LEFT",
    "Slowly Turn Face RIGHT",
  ];

  final List<String> _shortLabels = [
    "Front",
    "Left",
    "Right",
  ];

  late final List<File?> _capturedFiles;

  bool get _allThreeCaptured => _capturedFiles.every((f) => f != null);

  @override
  void initState() {
    super.initState();
    _currentDirectionIndex = widget.initialIndex.clamp(0, 2);
    _capturedFiles = List.filled(3, null);
    if (widget.initialFiles != null) {
      for (int i = 0; i < widget.initialFiles!.length && i < 3; i++) {
        _capturedFiles[i] = widget.initialFiles![i];
      }
    }
  }

  /// Capture a real photo from camera or gallery for the selected direction
  Future<void> _onCapturePhoto(ImageSource source) async {
    setState(() => _isCapturing = true);

    try {
      final File? file = await FaceRecognitionService.pickImage(source);

      if (file != null) {
        final res = await FaceRecognitionService.validateFaceImage(file);
        if (res.isValid) {
          setState(() {
            _capturedFiles[_currentDirectionIndex] = file;
            final nextUncaptured = _capturedFiles.indexWhere((f) => f == null);
            if (nextUncaptured != -1) {
              _currentDirectionIndex = nextUncaptured;
            }
          });
          if (mounted) {
            final count = _capturedFiles.where((f) => f != null).length;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text("Photo $count of 3 captured & fitted ✓"),
                duration: const Duration(seconds: 1),
                backgroundColor: AppTheme.presentGreen,
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(res.message), backgroundColor: AppTheme.absentRed),
            );
          }
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  IconData _poseIconForIndex(int idx) {
    if (idx == 1) return Icons.turn_left_rounded;
    if (idx == 2) return Icons.turn_right_rounded;
    return Icons.face_retouching_natural_rounded;
  }

  void _showRetakeOptions() {
    if (_isCapturing) return;
    final dark = AppTheme.isDark(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: dark ? const Color(0xFF131B2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                "Retake ${_shortLabels[_currentDirectionIndex]} Photo",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.getTextPrimary(ctx),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.primaryBlue,
                  child: Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                ),
                title: Text(
                  "Take Photo (Camera)",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.getTextPrimary(ctx),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _onCapturePhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.aiPurple,
                  child: Icon(Icons.photo_library_rounded, color: Colors.white, size: 20),
                ),
                title: Text(
                  "Choose from Gallery",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.getTextPrimary(ctx),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _onCapturePhoto(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final capturedCount = _capturedFiles.where((f) => f != null).length;
    final currentPhoto = _capturedFiles[_currentDirectionIndex];

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            DaydreamTopBar(
              eyebrow: "Biometrics • 3 Angles",
              title: "Face Registration",
              actions: [
                if (capturedCount > 0)
                  GlassTextPill(
                    label: "Done",
                    onTap: () => Navigator.pop(context, _capturedFiles),
                  ),
              ],
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
            // 3 Thumbnail Slots Bar (Front, Left, Right)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: CustomCard(
                isGlass: true,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Captured: $capturedCount / 3 Angles",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppTheme.getTextPrimary(context),
                          ),
                        ),
                        Text(
                          _allThreeCaptured ? "All 3 Ready ✓" : "Tap slot to select",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _allThreeCaptured
                                ? AppTheme.presentGreen
                                : AppTheme.getTextSecondary(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: List.generate(3, (idx) {
                        final file = _capturedFiles[idx];
                        final isSelected = idx == _currentDirectionIndex;

                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _currentDirectionIndex = idx),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 76,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppTheme.primaryBlue
                                      : (file != null
                                          ? AppTheme.presentGreen
                                          : AppTheme.getBorder(context)),
                                  width: isSelected ? 2.2 : 1.3,
                                ),
                                color: isSelected
                                    ? AppTheme.primaryBlue.withOpacity(dark ? 0.16 : 0.08)
                                    : (dark ? Colors.white.withOpacity(0.03) : Colors.black.withOpacity(0.02)),
                              ),
                              child: file != null
                                  ? Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: Image.file(file, fit: BoxFit.cover),
                                        ),
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: Container(
                                            padding: const EdgeInsets.all(2),
                                            decoration: const BoxDecoration(
                                              color: AppTheme.presentGreen,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.check, size: 11, color: Colors.white),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: 0,
                                          left: 0,
                                          right: 0,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withOpacity(0.65),
                                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                                            ),
                                            child: Text(
                                              _shortLabels[idx],
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          _poseIconForIndex(idx),
                                          size: 22,
                                          color: isSelected
                                              ? AppTheme.primaryBlue
                                              : AppTheme.getTextSecondary(context),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _shortLabels[idx],
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                            color: isSelected
                                                ? AppTheme.primaryBlue
                                                : AppTheme.getTextSecondary(context),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 6),

            // Direction Instruction Banner
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CustomCard(
                isGlass: true,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: currentPhoto != null ? AppTheme.presentGreen : AppTheme.primaryBlue,
                      child: Text(
                        "${_currentDirectionIndex + 1}",
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _directions[_currentDirectionIndex],
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                    ),
                    if (currentPhoto != null)
                      const StatusBadge(label: "Fitted ✓", color: AppTheme.presentGreen),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Face-Fit Visualization & Preview Frame
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF0B1120) : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                  border: Border.all(
                    color: currentPhoto != null
                        ? AppTheme.presentGreen
                        : AppTheme.primaryBlue.withOpacity(0.5),
                    width: currentPhoto != null ? 2.5 : 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusLarge - 1),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (currentPhoto != null)
                        Image.file(
                          currentPhoto,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                        )
                      else
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _poseIconForIndex(_currentDirectionIndex),
                                size: 78,
                                color: AppTheme.presentGreen.withOpacity(0.75),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _isCapturing
                                    ? "Opening camera..."
                                    : "Fit your face inside the oval guide",
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _directions[_currentDirectionIndex],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Oval Face Alignment Visualization
                      CustomPaint(
                        size: Size.infinite,
                        painter: FaceOverlayPainter(
                          isDetected: currentPhoto != null || !_isCapturing,
                          directionInstruction: _directions[_currentDirectionIndex],
                        ),
                      ),

                      // Top Status Indicator Pill (Green mark when ready / captured)
                      Positioned(
                        top: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: currentPhoto != null
                                ? AppTheme.presentGreen.withOpacity(0.92)
                                : Colors.black.withOpacity(0.65),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: currentPhoto != null
                                  ? Colors.white.withOpacity(0.6)
                                  : AppTheme.presentGreen.withOpacity(0.7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                currentPhoto != null
                                    ? Icons.check_circle_rounded
                                    : Icons.verified_user_outlined,
                                color: currentPhoto != null ? Colors.white : AppTheme.presentGreen,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                currentPhoto != null
                                    ? "${_shortLabels[_currentDirectionIndex]} Face Fitted & Captured ✓"
                                    : "Align face in green oval & tap Capture",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Controls
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                children: [
                  if (_allThreeCaptured) ...[
                    CustomButton(
                      text: "Complete Face Registration ✓",
                      onPressed: () => Navigator.pop(context, _capturedFiles),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text("Retake ${_shortLabels[_currentDirectionIndex]} Photo"),
                      onPressed: _isCapturing ? null : _showRetakeOptions,
                    ),
                  ] else if (currentPhoto != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: CustomButton(
                            text: "Retake",
                            isSecondary: true,
                            onPressed: _isCapturing ? null : _showRetakeOptions,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: CustomButton(
                            text: "Next Angle",
                            onPressed: () {
                              final nextIdx = _capturedFiles.indexWhere((f) => f == null);
                              if (nextIdx != -1) {
                                setState(() => _currentDirectionIndex = nextIdx);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    CustomButton(
                      text: "Capture ${_shortLabels[_currentDirectionIndex]} Photo (Camera)",
                      icon: Icons.camera_alt_rounded,
                      isLoading: _isCapturing,
                      onPressed: _isCapturing ? null : () => _onCapturePhoto(ImageSource.camera),
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      icon: const Icon(Icons.upload_file_outlined, size: 18),
                      label: const Text("Select from Gallery Instead"),
                      onPressed: _isCapturing ? null : () => _onCapturePhoto(ImageSource.gallery),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
          ],
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const StatusBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}
