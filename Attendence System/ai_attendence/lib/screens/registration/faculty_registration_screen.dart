import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../models/subject_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/email_otp_service.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/email_otp_field.dart';
import '../faculty/faculty_dashboard.dart';
import '../auth/terms_conditions_screen.dart';

class FacultyRegistrationScreen extends StatefulWidget {
  final EmailOtpService? emailOtpService;

  const FacultyRegistrationScreen({super.key, this.emailOtpService});

  @override
  State<FacultyRegistrationScreen> createState() => _FacultyRegistrationScreenState();
}

class _FacultyRegistrationScreenState extends State<FacultyRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _facultyIdCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  String _selectedDepartment = AppConfig.departments.first;
  final _designationCtrl = TextEditingController();

  List<SubjectModel> _availableSubjects = [];
  final List<String> _selectedSubjectIds = [];
  bool _isLoadingSubjects = true;
  String? _subjectError;
  bool _termsAccepted = false;
  bool _obscurePassword = true;
  bool _isEmailVerified = false;
  String? _verifiedEmail;
  // ignore: unused_field
  String? _supabaseAccessToken;
  String? _emailVerificationGateError;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
  }

  Future<void> _loadSubjects() async {
    setState(() {
      _isLoadingSubjects = true;
      _subjectError = null;
    });
    try {
      final subs = await MongoDbService.getSubjects();
      if (mounted) {
        setState(() {
          _availableSubjects = subs.where((s) => s.subjectName.trim().isNotEmpty).toList();
          _isLoadingSubjects = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingSubjects = false;
          _subjectError = "Failed to load subjects";
        });
      }
    }
  }

  String _idForSubject(SubjectModel sub) {
    return sub.subjectId.trim().isNotEmpty ? sub.subjectId.trim() : sub.id.trim();
  }

  String _nameForSubjectId(String id) {
    for (final s in _availableSubjects) {
      if (_idForSubject(s) == id) return s.subjectName;
    }
    return "Subject";
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _facultyIdCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _mobileCtrl.dispose();
    _designationCtrl.dispose();
    super.dispose();
  }

  Future<void> _openSubjectPicker() async {
    if (_isLoadingSubjects) return;
    if (_availableSubjects.isEmpty) {
      await _loadSubjects();
      if (!mounted || _availableSubjects.isEmpty) return;
    }

    final tempSelected = Set<String>.from(_selectedSubjectIds);
    String searchQuery = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.isDark(context) ? const Color(0xFF131B2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = _availableSubjects.where((s) {
              if (searchQuery.isEmpty) return true;
              final q = searchQuery.toLowerCase();
              return s.subjectName.toLowerCase().contains(q) ||
                  s.department.toLowerCase().contains(q) ||
                  s.year.toLowerCase().contains(q);
            }).toList();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 16,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
                ),
                child: SizedBox(
                  height: MediaQuery.of(ctx).size.height * 0.65,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Select Assigned Subjects",
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.getTextPrimary(ctx),
                            ),
                          ),
                          Text(
                            "${tempSelected.length} selected",
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.aiPurple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        onChanged: (v) => setModalState(() => searchQuery = v.trim()),
                        style: TextStyle(color: AppTheme.getTextPrimary(ctx), fontSize: 14),
                        decoration: InputDecoration(
                          hintText: "Search subjects...",
                          prefixIcon: const Icon(Icons.search, size: 20, color: AppTheme.aiPurple),
                          filled: true,
                          fillColor: AppTheme.isDark(ctx)
                              ? Colors.white.withOpacity(0.05)
                              : Colors.black.withOpacity(0.04),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  "No matching subjects found",
                                  style: TextStyle(color: AppTheme.getTextSecondary(ctx)),
                                ),
                              )
                            : ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (_, idx) {
                                  final sub = filtered[idx];
                                  final subId = _idForSubject(sub);
                                  final isChecked = tempSelected.contains(subId);
                                  final subtitleParts = <String>[
                                    if (sub.year.trim().isNotEmpty) sub.year.trim(),
                                    if (sub.department.trim().isNotEmpty) sub.department.trim(),
                                  ];

                                  return CheckboxListTile(
                                    value: isChecked,
                                    activeColor: AppTheme.aiPurple,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      sub.subjectName,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.getTextPrimary(ctx),
                                      ),
                                    ),
                                    subtitle: subtitleParts.isNotEmpty
                                        ? Text(
                                            subtitleParts.join(" • "),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.getTextSecondary(ctx),
                                            ),
                                          )
                                        : null,
                                    onChanged: (checked) {
                                      setModalState(() {
                                        if (checked == true) {
                                          tempSelected.add(subId);
                                        } else {
                                          tempSelected.remove(subId);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 12),
                      CustomButton(
                        text: "Done (${tempSelected.length})",
                        isAiStyle: true,
                        onPressed: () {
                          setState(() {
                            _selectedSubjectIds
                              ..clear()
                              ..addAll(tempSelected);
                            _subjectError = null;
                          });
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _onRegister() async {
    final isFormValid = _formKey.currentState!.validate();
    if (_selectedSubjectIds.isEmpty) {
      setState(() => _subjectError = "Please select at least one subject");
    } else {
      setState(() => _subjectError = null);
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
        ),
      );
      return;
    }

    if (isFormValid &&
        _selectedSubjectIds.isNotEmpty &&
        _isEmailVerified &&
        _termsAccepted) {
      final auth = Provider.of<AuthProvider>(context, listen: false);

      final success = await auth.registerFaculty(
        name: _nameCtrl.text.trim(),
        facultyId: _facultyIdCtrl.text.trim(),
        email: email,
        mobile: _mobileCtrl.text.trim(),
        department: _selectedDepartment,
        designation: _designationCtrl.text.trim(),
        subjects: List<String>.from(_selectedSubjectIds),
        password: _passwordCtrl.text.trim(),
      );

      if (success && mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const FacultyDashboard()),
          (route) => false,
        );
      }
    } else if (!_termsAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please accept Terms & Conditions to proceed."),
          backgroundColor: AppTheme.absentRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            const DaydreamTopBar(
              eyebrow: "Instructor Onboarding",
              title: "Faculty Registration",
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: AppTheme.gutter, vertical: 16.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const EyebrowHeadline(
                          eyebrow: "New Faculty Profile",
                          title: "Faculty Onboarding",
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Register your faculty credentials to manage sessions and student attendance.",
                          style: AppTheme.bodySm(context),
                        ),
                        const SizedBox(height: 20),

                CustomCard(
                  isGlass: true,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      _buildTextField(
                        context,
                        controller: _nameCtrl,
                        label: "Full Name",
                        hint: "e.g. Dr. Rajesh Kulkarni",
                        icon: Icons.person_outline,
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        context,
                        controller: _facultyIdCtrl,
                        label: "Faculty ID",
                        hint: "e.g. FAC-102",
                        icon: Icons.badge_outlined,
                      ),
                      const SizedBox(height: 16),
                      EmailOtpField(
                        controller: _emailCtrl,
                        isVerified: _isEmailVerified,
                        otpService: widget.emailOtpService,
                        externalError: _emailVerificationGateError,
                        useUppercaseLabel: true,
                        label: "Official Email",
                        hint: "e.g. rajesh.k@college.edu",
                        onVerificationChanged: (verified, {email, accessToken}) {
                          setState(() {
                            _isEmailVerified = verified;
                            _verifiedEmail = verified
                                ? (email ?? _emailCtrl.text.trim())
                                : null;
                            _supabaseAccessToken = verified ? accessToken : null;
                            if (verified) {
                              _emailVerificationGateError = null;
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        context,
                        controller: _passwordCtrl,
                        label: "Account Password",
                        hint: "Create a secure password",
                        icon: Icons.lock_outline,
                        obscureText: _obscurePassword,
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: AppTheme.getTextSecondary(context),
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        context,
                        controller: _mobileCtrl,
                        label: "Contact Mobile",
                        hint: "10-digit mobile number",
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "DEPARTMENT",
                            style: AppTheme.labelUppercase(context),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            value: _selectedDepartment,
                            isExpanded: true,
                            style: AppTheme.bodyMd(context),
                            dropdownColor: AppTheme.isDark(context)
                                ? const Color(0xFF1C2638)
                                : Colors.white,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.business_outlined,
                                  color: AppTheme.primary, size: 20),
                            ),
                            items: AppConfig.departments.map((dept) {
                              return DropdownMenuItem<String>(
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
                                setState(() => _selectedDepartment = val);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        context,
                        controller: _designationCtrl,
                        label: "Designation",
                        hint: "e.g. Assistant Professor",
                        icon: Icons.work_outline,
                      ),
                      const SizedBox(height: 16),
                      _buildSubjectDropdown(context),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Terms & Conditions Checkbox
                Row(
                  children: [
                    Checkbox(
                      value: _termsAccepted,
                      activeColor: AppTheme.aiPurple,
                      onChanged: (val) => setState(() => _termsAccepted = val ?? false),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const TermsConditionsScreen(isRegistrationFlow: true)),
                          );
                        },
                        child: Text.rich(
                          TextSpan(
                            text: "I agree to the ",
                            style: TextStyle(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                            children: const [
                              TextSpan(
                                text: "Terms & Conditions",
                                style: TextStyle(
                                  color: AppTheme.aiPurple,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                CustomButton(
                  text: "Complete Registration",
                  icon: Icons.check_circle_outline,
                  isAiStyle: true,
                  isLoading: auth.isLoading,
                  onPressed: _onRegister,
                ),
                const SizedBox(height: 24),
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

  Widget _buildSubjectDropdown(BuildContext context) {
    final dark = AppTheme.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "ASSIGNED SUBJECTS",
          style: AppTheme.labelUppercase(context),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: _openSubjectPicker,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: dark ? Colors.white.withOpacity(0.06) : Colors.white.withOpacity(0.40),
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                color: _subjectError != null
                    ? AppTheme.error
                    : AppTheme.getBorder(context),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.menu_book_outlined, color: AppTheme.primary, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: _isLoadingSubjects
                      ? Text(
                          "Loading subjects...",
                          style: AppTheme.bodySm(context),
                        )
                      : Text(
                          _selectedSubjectIds.isEmpty
                              ? "Select one or more subjects"
                              : _selectedSubjectIds.map(_nameForSubjectId).join(", "),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyMd(
                            context,
                            color: _selectedSubjectIds.isEmpty
                                ? AppTheme.getTextSecondary(context).withOpacity(0.55)
                                : AppTheme.getTextPrimary(context),
                          ),
                        ),
                ),
                const SizedBox(width: 8),
                _isLoadingSubjects
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.arrow_drop_down_rounded,
                        color: AppTheme.getTextSecondary(context),
                      ),
              ],
            ),
          ),
        ),
        if (_selectedSubjectIds.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _selectedSubjectIds.map((id) {
              return Chip(
                label: Text(
                  _nameForSubjectId(id),
                  style: AppTheme.bodySm(context, color: AppTheme.primary)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                backgroundColor: dark ? Colors.white.withOpacity(0.10) : Colors.white.withOpacity(0.60),
                side: BorderSide(color: AppTheme.primary.withOpacity(0.30)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusPill)),
                deleteIconColor: AppTheme.primary,
                onDeleted: () {
                  setState(() {
                    _selectedSubjectIds.remove(id);
                  });
                },
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
        ],
        if (_subjectError != null) ...[
          const SizedBox(height: 6),
          Text(
            _subjectError!,
            style: AppTheme.bodySm(context, color: AppTheme.error),
          ),
        ],
      ],
    );
  }

  Widget _buildTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    Widget? suffixIcon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: AppTheme.labelUppercase(context),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: AppTheme.bodyMd(context),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: AppTheme.primary, size: 20),
            suffixIcon: suffixIcon,
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return "Please fill this field";
            }
            return null;
          },
        ),
      ],
    );
  }
}
