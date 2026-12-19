import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/step_indicator.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/email_otp_field.dart';
import '../../services/device_binding_service.dart';
import '../../services/email_otp_service.dart';
import '../../services/mongodb_service.dart';
import 'face_registration_screen.dart';
import 'registration_success_screen.dart';

class StudentRegistrationFlow extends StatefulWidget {
  final EmailOtpService? emailOtpService;
  final bool skipDatabaseCheck;

  const StudentRegistrationFlow({
    super.key,
    this.emailOtpService,
    this.skipDatabaseCheck = false,
  });

  @override
  State<StudentRegistrationFlow> createState() => _StudentRegistrationFlowState();
}

class _StudentRegistrationFlowState extends State<StudentRegistrationFlow> {
  int _currentStep = 0;
  bool _isCheckingAccount = false;

  // Step 1 Controllers
  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _rollNoCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isEmailVerified = false;
  String? _verifiedEmail;
  String? _supabaseAccessToken;
  String? _emailVerificationGateError;

  String _selectedBranch = "Computer Engineering";
  String _selectedYear = "SE";
  String _selectedDivision = "A";
  String _selectedCourse = "B.Tech";

  final List<String> _branchOptions = AppConfig.departments;
  final List<String> _yearOptions = ["FE", "SE", "TE", "BE"];
  final List<String> _divisionOptions = ["A", "B", "C", "D"];
  final List<String> _courseOptions = [
    "B.E.",
    "B.Tech",
    "M.E.",
    "M.Tech",
    "BCA",
    "MCA",
    "BBA",
    "MBA",
    "B.Sc",
    "M.Sc",
    "B.Com",
    "M.Com",
    "Diploma",
    "Ph.D",
  ];

  // 3 Direction Captured Real Face Image Files:
  // Index 0: Front | Index 1: Turn Left | Index 2: Turn Right
  final List<File?> _capturedFaceFiles = List.filled(3, null);

  final List<String> _faceAngleTitles = [
    "1. Front View",
    "2. Turn Left",
    "3. Turn Right",
  ];

  final List<String> _faceAngleSubtitles = [
    "Look straight",
    "Turn face left",
    "Turn face right",
  ];

  // Step 4: Device binding status (kept for future)
  String _deviceId = "";
  bool _isDeviceBound = false;

  @override
  void initState() {
    super.initState();
    _fetchDeviceId();
  }

  void _fetchDeviceId() async {
    final devId = await DeviceBindingService.getDeviceId();
    if (mounted) {
      setState(() {
        _deviceId = devId;
      });
    }
  }

  /// Validates Step 0 form, ensures email OTP is verified, and queries MongoDB for duplicates
  Future<void> _handleStep0ValidationAndNext() async {
    // 1. Validate Form input syntax
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final email = _emailCtrl.text.trim();
    if (!_isEmailVerified || _verifiedEmail != email) {
      setState(() {
        _emailVerificationGateError = "Please verify your email to continue";
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please verify your email to continue"),
          backgroundColor: AppTheme.absentRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (widget.skipDatabaseCheck) {
      setState(() => _currentStep = 1);
      return;
    }

    setState(() => _isCheckingAccount = true);

    try {
      final rollNo = _rollNoCtrl.text.trim();

      // Check if email already registered in MongoDB students collection
      final existingEmailStudent = await MongoDbService.getStudentByEmail(email);
      if (existingEmailStudent != null) {
        if (!mounted) return;
        setState(() => _isCheckingAccount = false);
        _showAlreadyRegisteredDialog(
          title: "Email Already Registered",
          message:
              "A student account with the email '$email' is already registered in the system.\n\nPlease log in to your existing account or enter a different email address.",
        );
        return;
      }

      // Check if roll number already registered in MongoDB students collection
      final existingRollStudent = await MongoDbService.getStudentByRollNumber(rollNo);
      if (existingRollStudent != null) {
        if (!mounted) return;
        setState(() => _isCheckingAccount = false);
        _showAlreadyRegisteredDialog(
          title: "Roll Number Already Registered",
          message:
              "A student with Roll Number '$rollNo' is already registered in the system.\n\nPlease check your roll number or log in.",
        );
        return;
      }

      // No duplicate found -> proceed to Face Registration
      if (mounted) {
        setState(() {
          _isCheckingAccount = false;
          _currentStep = 1;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCheckingAccount = false);
        // If connection fails, allow user to proceed or notify
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Account verification notice: $e"),
            backgroundColor: Colors.orange,
          ),
        );
        setState(() => _currentStep = 1);
      }
    }
  }

  /// Dialog shown when email or roll number is already in use
  void _showAlreadyRegisteredDialog({required String title, required String message}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.getSurface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(fontSize: 14, height: 1.4, color: AppTheme.getTextSecondary(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text("Change Details", style: TextStyle(color: AppTheme.getTextSecondary(context), fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop(); // Go back to student login
            },
            child: const Text("Go to Login", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// Opens face registration camera screen and captures images
  Future<void> _openFaceCaptureScreen({int initialIndex = 0}) async {
    final dynamic result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FaceRegistrationScreen(
          initialFiles: _capturedFaceFiles,
          initialIndex: initialIndex,
        ),
      ),
    );

    if (result is List) {
      setState(() {
        for (int i = 0; i < result.length && i < 3; i++) {
          if (result[i] is File) {
            _capturedFaceFiles[i] = result[i] as File;
          }
        }
      });
    }
  }

  void _onNextStep() {
    if (_currentStep == 0) {
      _handleStep0ValidationAndNext();
    } else if (_currentStep == 1) {
      // Validate that all 3 face photos are captured before moving to Review
      final capturedCount = _capturedFaceFiles.where((f) => f != null).length;
      if (capturedCount == 3) {
        setState(() {
          _currentStep = 2; // Jump directly to Review (device binding unlinked)
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Please complete photo capture for all 3 angles ($capturedCount/3 captured)."),
            backgroundColor: AppTheme.absentRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else if (_currentStep == 2) {
      // Submit registration data to backend
      _submitFinalRegistration();
    }
  }

  void _submitFinalRegistration() async {
    final nonNullFiles = _capturedFaceFiles.whereType<File>().toList();
    if (nonNullFiles.length != 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("All 3 face photos (Front, Left, Right) are required for biometric registration."),
          backgroundColor: AppTheme.absentRed,
        ),
      );
      return;
    }

    // Show non-dismissible modal progress dialog while AI processes the 3 images
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppTheme.getSurface(context),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 50,
                  height: 50,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.5,
                    valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryBlue),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  "Registering Face Biometrics...",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  "Extracting facial embeddings from 3 photos.\nPlease wait, the AI server is processing...",
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.getTextSecondary(context),
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final enteredPassword = _passwordCtrl.text.trim();
    final passwordToSave = enteredPassword.isNotEmpty
        ? enteredPassword
        : _fullNameCtrl.text.trim().split(RegExp(r'\s+')).first;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final result = await auth.registerStudentComplete(
      name: _fullNameCtrl.text.trim(),
      rollNumber: _rollNoCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      mobile: _mobileCtrl.text.trim(),
      password: passwordToSave,
      course: _selectedCourse,
      year: _selectedYear,
      division: _selectedDivision,
      department: _selectedBranch,
      imageFiles: nonNullFiles,
      supabaseAccessToken: _supabaseAccessToken,
    );

    // Dismiss the modal progress dialog
    if (mounted && Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
    }

    final success = result['success'] == true && (result['statusCode'] == 200 || result['statusCode'] == null);

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RegistrationSuccessScreen(
            name: _fullNameCtrl.text.trim(),
            rollNumber: _rollNoCtrl.text.trim(),
            studentClass: "$_selectedYear-$_selectedDivision",
          ),
        ),
      );
    } else {
      _showRegistrationErrorDialog(
        errorMessage: result['message']?.toString() ?? 'Registration rejected by AI server (HTTP 400).',
      );
    }
  }

  /// Dialog shown when AI face recognition webhook returns status 400 or fails
  void _showRegistrationErrorDialog({required String errorMessage}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.getSurface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.absentRed.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.cancel_outlined, color: AppTheme.absentRed, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Face Registration Failed",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.absentRed.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.absentRed.withOpacity(0.3)),
              ),
              child: Text(
                errorMessage,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.absentRed),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "The AI model could not detect or verify a valid face in the captured photos.\n\nPlease retake clear photos with:\n• Bright, even lighting (no glare or dark shadows)\n• Sharp focus on the face without blur\n• Accurate poses for each of the 3 angles (Front, Left, Right)",
              style: TextStyle(fontSize: 13, height: 1.4, color: AppTheme.getTextSecondary(context)),
            ),
          ],
        ),
        actions: [
          ElevatedButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text("Retake Photos"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              setState(() {
                _currentStep = 1; // Take user back to Face Registration step to retake
              });
            },
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text("Close", style: TextStyle(color: AppTheme.getTextSecondary(context))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    final stepTitles = [
      "Personal Details",
      "Face Registration",
      // "Device Binding", // Kept for future activation
      "Final Review",
    ];

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            const DaydreamTopBar(
              eyebrow: "Student Onboarding",
              title: "Create Account",
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 14, AppTheme.gutter, 8),
              child: StepIndicator(
                currentStep: _currentStep,
                totalSteps: 3,
                stepTitles: stepTitles,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.gutter),
                child: _buildCurrentStepView(),
              ),
            ),
            // Floating Glass Action Controls
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppTheme.gutter, 0, AppTheme.gutter, 16),
                child: CustomCard(
                  borderRadius: AppTheme.radiusXl,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      if (_currentStep > 0) ...[
                        Expanded(
                          child: CustomButton(
                            text: "Back",
                            isSecondary: true,
                            onPressed: () {
                              setState(() {
                                _currentStep--;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: CustomButton(
                          text: _currentStep == 2 ? "Submit Registration" : "Continue",
                          isLoading: auth.isLoading || _isCheckingAccount,
                          onPressed: _onNextStep,
                        ),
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

  Widget _buildCurrentStepView() {
    switch (_currentStep) {
      case 0:
        return _buildStep1PersonalDetails();
      case 1:
        return _buildStep2FaceRegistration();
      case 2:
        return _buildStep4Review();
      case 99: // Reserved for future Device Binding re-activation
        return _buildStep3DeviceBinding();
      default:
        return Container();
    }
  }

  // STEP 1: Personal Details Form
  Widget _buildStep1PersonalDetails() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowHeadline(
            eyebrow: "Step 01 • Profile",
            title: "Personal & Academic",
          ),
          const SizedBox(height: 6),
          Text(
            "Please provide accurate details. Your roll number and email will be used to log in.",
            style: AppTheme.bodySm(context),
          ),
          const SizedBox(height: 20),
          CustomCard(
            padding: const EdgeInsets.all(AppTheme.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

          // Full Name
          Text("Full Name *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
          const SizedBox(height: 6),
          TextFormField(
            controller: _fullNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: "e.g. John Doe",
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return "Please enter your full name";
              if (v.trim().length < 3) return "Name must be at least 3 characters";
              if (!RegExp(r"^[a-zA-Z\s.'-]+$").hasMatch(v.trim())) {
                return "Full Name should contain only letters";
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Roll Number
          Text("Roll Number *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
          const SizedBox(height: 6),
          TextFormField(
            controller: _rollNoCtrl,
            decoration: const InputDecoration(
              hintText: "e.g. 111 or CS-2024-001",
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return "Please enter your roll number";
              if (!RegExp(r"^[a-zA-Z0-9_-]+$").hasMatch(v.trim())) {
                return "Enter a valid roll number (alphanumeric)";
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // College Email + 6-Digit Supabase OTP Verification
          EmailOtpField(
            controller: _emailCtrl,
            isVerified: _isEmailVerified,
            otpService: widget.emailOtpService,
            externalError: _emailVerificationGateError,
            label: "College Email *",
            hint: "e.g. student@college.edu",
            onVerificationChanged: (verified, {email, accessToken}) {
              setState(() {
                _isEmailVerified = verified;
                _verifiedEmail =
                    verified ? (email ?? _emailCtrl.text.trim()) : null;
                _supabaseAccessToken = verified ? accessToken : null;
                if (verified) {
                  _emailVerificationGateError = null;
                }
              });
            },
          ),
          const SizedBox(height: 16),

          // Mobile Number
          Text("Mobile Number *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
          const SizedBox(height: 6),
          TextFormField(
            controller: _mobileCtrl,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: const InputDecoration(
              hintText: "10-digit mobile number",
              prefixIcon: Icon(Icons.phone_outlined),
              counterText: "",
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return "Please enter your mobile number";
              if (!RegExp(r"^[0-9]{10}$").hasMatch(v.trim())) {
                return "Please enter a valid 10-digit mobile number";
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Login Password (defaults to First Name)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Login Password *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
              const Text(
                "Default: First Name",
                style: TextStyle(fontSize: 12, color: AppTheme.primaryBlue, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              hintText: "Enter password (or leave blank for First Name)",
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Branch Dropdown (1 branch per student)
          Text("Branch *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _selectedBranch,
            isExpanded: true,
            dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.domain_outlined)),
            items: _branchOptions
                .map((b) => DropdownMenuItem(
                      value: b,
                      child: Text(b, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                    ))
                .toList(),
            onChanged: (v) => setState(() => _selectedBranch = v!),
          ),
          const SizedBox(height: 16),

          // Course Dropdown
          Text("Course *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: _selectedCourse,
            isExpanded: true,
            dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.menu_book_outlined)),
            items: _courseOptions.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 14)))).toList(),
            onChanged: (v) => setState(() => _selectedCourse = v!),
          ),
          const SizedBox(height: 16),

          // Year and Division Row
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Year *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _selectedYear,
                      dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
                      decoration: const InputDecoration(),
                      items: _yearOptions.map((y) => DropdownMenuItem(value: y, child: Text(y))).toList(),
                      onChanged: (v) => setState(() => _selectedYear = v!),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Division *", style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.getTextPrimary(context))),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      value: _selectedDivision,
                      dropdownColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
                      decoration: const InputDecoration(),
                      items: _divisionOptions.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                      onChanged: (v) => setState(() => _selectedDivision = v!),
                    ),
                  ],
                ),
              ),
            ],
          ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // STEP 2: Face Registration — displays all 3 angle photo placeholders with actual images
  Widget _buildStep2FaceRegistration() {
    final dark = AppTheme.isDark(context);
    final capturedCount = _capturedFaceFiles.where((f) => f != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Face Registration",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: capturedCount == 3 ? AppTheme.presentGreen.withOpacity(0.12) : AppTheme.primaryBlue.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: capturedCount == 3 ? AppTheme.presentGreen : AppTheme.primaryBlue),
              ),
              child: Text(
                "$capturedCount of 3 Captured",
                style: TextStyle(
                  color: capturedCount == 3 ? AppTheme.presentGreen : AppTheme.primaryBlue,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          "Tap on any card to capture or retake that angle. All 3 photo angles (Front, Left, Right) are required for accurate AI verification.",
          style: TextStyle(fontSize: 13, color: AppTheme.getTextSecondary(context)),
        ),
        const SizedBox(height: 16),

        // Quick action banner
        CustomCard(
          isGlass: true,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: dark ? AppTheme.primaryBlue.withOpacity(0.2) : AppTheme.activeBg,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_enhance_rounded, color: AppTheme.primaryBlue, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      capturedCount == 3 ? "All 3 Photos Ready!" : "Guided Camera Session",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.getTextPrimary(context)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      capturedCount == 3
                          ? "You can review and continue to final review."
                          : "Step-by-step camera will guide Front, Left & Right poses.",
                      style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondary(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: capturedCount == 3 ? AppTheme.presentGreen : AppTheme.primaryBlue,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => _openFaceCaptureScreen(
                  initialIndex: _capturedFaceFiles.indexWhere((f) => f == null) != -1
                      ? _capturedFaceFiles.indexWhere((f) => f == null)
                      : 0,
                ),
                child: Text(
                  capturedCount == 3 ? "Retake" : "Open Camera",
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Text(
          "Required Photo Angles",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
        ),
        const SizedBox(height: 12),

        // 3 Angle Placeholders Grid — Real photos rendered when captured
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.68,
          ),
          itemCount: 3,
          itemBuilder: (ctx, idx) {
            final file = _capturedFaceFiles[idx];
            final isCaptured = file != null;

            return InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
              onTap: () => _openFaceCaptureScreen(initialIndex: idx),
              child: Container(
                decoration: BoxDecoration(
                  color: isCaptured
                      ? AppTheme.getSurface(context)
                      : (dark ? const Color(0xFF131B2E) : const Color(0xFFF8FAFC)),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  border: Border.all(
                    color: isCaptured ? AppTheme.presentGreen : AppTheme.getBorder(context),
                    width: isCaptured ? 2.0 : 1.2,
                  ),
                  boxShadow: [
                    if (isCaptured)
                      BoxShadow(
                        color: AppTheme.presentGreen.withOpacity(0.12),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMedium - 1),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // If captured, display the ACTUAL image file!
                      if (isCaptured)
                        Image.file(
                          file,
                          fit: BoxFit.cover,
                        )
                      else
                        // Placeholder state
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: dark ? AppTheme.primaryBlue.withOpacity(0.18) : Colors.blue.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.add_a_photo_outlined, size: 28, color: AppTheme.primaryBlue),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _faceAngleTitles[idx],
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _faceAngleSubtitles[idx],
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 10, color: AppTheme.getTextSecondary(context)),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: dark ? AppTheme.primaryBlue.withOpacity(0.15) : AppTheme.activeBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                "Tap to Capture",
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: dark ? Colors.white : AppTheme.primaryBlue),
                              ),
                            ),
                          ],
                        ),

                      // If captured: overlay status bar and retake badge
                      if (isCaptured) ...[
                        // Verified badge on top
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.presentGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check, size: 12, color: Colors.white),
                                SizedBox(width: 3),
                                Text(
                                  "Verified",
                                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Retake button on bottom
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.black.withOpacity(0.8),
                                  Colors.black.withOpacity(0.0),
                                ],
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _faceAngleTitles[idx],
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                const Icon(Icons.edit, color: Colors.white, size: 14),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  // STEP 3: Device Binding (kept for future re-linking)
  Widget _buildStep3DeviceBinding() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Secure Your Account", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        const SizedBox(height: 4),
        const Text("Your account will be linked to this trusted device to reduce unauthorized attendance attempts.", style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
        const SizedBox(height: 24),

        CustomCard(
          isGlass: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.phonelink_lock_rounded, size: 54, color: AppTheme.primaryBlue),
              const SizedBox(height: 16),
              Text(
                "Trusted Device Identifier",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: AppTheme.getSurfaceContainer(context), borderRadius: BorderRadius.circular(8)),
                child: Text(_deviceId, style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.getTextPrimary(context))),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_isDeviceBound ? Icons.verified : Icons.error_outline, color: _isDeviceBound ? AppTheme.presentGreen : AppTheme.warningOrange, size: 20),
                  const SizedBox(width: 8),
                  Text(_isDeviceBound ? "Device Bound & Verified ✓" : "Ready to bind device", style: TextStyle(fontWeight: FontWeight.bold, color: _isDeviceBound ? AppTheme.presentGreen : AppTheme.warningOrange)),
                ],
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: _isDeviceBound ? "Re-Bind Device" : "Bind Device",
                onPressed: () {
                  setState(() {
                    _isDeviceBound = true;
                  });
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // STEP 4: Review Registration
  Widget _buildStep4Review() {
    final dark = AppTheme.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Review Registration",
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
        ),
        const SizedBox(height: 4),
        Text(
          "Please confirm your details and captured photos before submitting.",
          style: TextStyle(fontSize: 13, color: AppTheme.getTextSecondary(context)),
        ),
        const SizedBox(height: 20),

        CustomCard(
          isGlass: true,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _ReviewRow(label: "Full Name", value: _fullNameCtrl.text),
              _ReviewRow(label: "Roll Number", value: _rollNoCtrl.text),
              _ReviewRow(label: "College Email", value: _emailCtrl.text),
              _ReviewRow(label: "Mobile Number", value: _mobileCtrl.text),
              _ReviewRow(label: "Course", value: _selectedCourse),
              _ReviewRow(label: "Class", value: "$_selectedYear - Division $_selectedDivision"),
              _ReviewRow(label: "Branch", value: _selectedBranch),
              const _ReviewRow(label: "Face Photos", value: "3 Angles Captured & Verified ✓"),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Text(
          "Captured Face Photos",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
        ),
        const SizedBox(height: 10),

        // Thumbnails row in review
        Row(
          children: List.generate(3, (idx) {
            final file = _capturedFaceFiles[idx];
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                height: 80,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.presentGreen),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: file != null
                      ? Image.file(file, fit: BoxFit.cover)
                      : Container(color: dark ? const Color(0xFF1E293B) : Colors.grey.shade200),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _ReviewRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReviewRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: AppTheme.getTextSecondary(context))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.getTextPrimary(context)),
            ),
          ),
        ],
      ),
    );
  }
}
