import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../models/user_model.dart';
import '../../services/mongodb_service.dart';
import '../../widgets/custom_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/daydream_widgets.dart';
import '../../widgets/profile_avatar_widget.dart';
import '../auth/welcome_screen.dart';
import '../auth/terms_conditions_screen.dart';
import 'about_us_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isUploadingPhoto = false;

  String _resolveAvatarRole(UserModel? user) =>
      user?.role == UserRole.faculty ? 'faculty' : 'student';

  String _resolveAvatarUserId(UserModel? user) {
    if (user == null) return '';
    if (user.role == UserRole.faculty) {
      return (user.facultyId != null && user.facultyId!.trim().isNotEmpty)
          ? user.facultyId!.trim()
          : user.id.trim();
    }
    if (user.id.trim().isNotEmpty) return user.id.trim();
    if (user.studentId != null && user.studentId!.trim().isNotEmpty) {
      return user.studentId!.trim();
    }
    return (user.rollNumber ?? '').trim();
  }

  Future<void> _onChangePhoto(UserModel? user) async {
    final userId = _resolveAvatarUserId(user);
    if (userId.isEmpty) return;
    await showProfilePhotoPickerSheet(
      context,
      role: _resolveAvatarRole(user),
      userId: userId,
      onUploadStarted: () {
        if (mounted) setState(() => _isUploadingPhoto = true);
      },
      onUploadFinished: () {
        if (mounted) setState(() => _isUploadingPhoto = false);
      },
    );
  }

  void _onLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Logout Confirmation"),
        content:
            const Text("Are you sure you want to log out from this device?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: AppTheme.absentRed),
            onPressed: () async {
              Navigator.pop(ctx);
              final auth = Provider.of<AuthProvider>(context, listen: false);
              await auth.logout();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                  (route) => false,
                );
              }
            },
            child: const Text("Log Out"),
          ),
        ],
      ),
    );
  }

  void _showThemeDialog(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("App Appearance"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<ThemeMode>(
              title: const Text("System Default"),
              subtitle: const Text("Matches device light or dark mode"),
              value: ThemeMode.system,
              groupValue: themeProvider.themeMode,
              onChanged: (mode) {
                if (mode != null) themeProvider.setThemeMode(mode);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile<ThemeMode>(
              title: const Text("Light Mode"),
              subtitle: const Text("Clean academic light theme"),
              value: ThemeMode.light,
              groupValue: themeProvider.themeMode,
              onChanged: (mode) {
                if (mode != null) themeProvider.setThemeMode(mode);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile<ThemeMode>(
              title: const Text("Dark Mode"),
              subtitle: const Text("High contrast night theme"),
              value: ThemeMode.dark,
              groupValue: themeProvider.themeMode,
              onChanged: (mode) {
                if (mode != null) themeProvider.setThemeMode(mode);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final user = auth.currentUser;
    final isFaculty = user?.role == UserRole.faculty;

    String themeLabel = "System Default";
    if (theme.themeMode == ThemeMode.light) {
      themeLabel = "Light Mode";
    } else if (theme.themeMode == ThemeMode.dark) {
      themeLabel = "Dark Mode";
    }

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: AppTheme.getBackground(context),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              const DaydreamTopBar(
                eyebrow: "ACCOUNT & SETTINGS",
                title: "User Profile",
                showBack: false,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 124),
                  child: Column(
                    children: [
                      // Header Card
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusXl,
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            ProfileAvatarWidget(
                              role: _resolveAvatarRole(user),
                              userId: _resolveAvatarUserId(user),
                              fallbackName: user?.name ??
                                  (isFaculty ? "Faculty" : "Student"),
                              radius: 40,
                              showEditBadge: true,
                              isUploading: _isUploadingPhoto,
                              accentColor: isFaculty
                                  ? AppTheme.aiPurple
                                  : AppTheme.primary,
                              onTap: () => _onChangePhoto(user),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              user?.name ?? "Student",
                              textAlign: TextAlign.center,
                              style: AppTheme.headlineMd(context).copyWith(
                                  fontSize: 22, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 5),
                              decoration: BoxDecoration(
                                color: (isFaculty
                                        ? AppTheme.aiPurple
                                        : AppTheme.primary)
                                    .withOpacity(0.14),
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusPill),
                                border: Border.all(
                                  color: (isFaculty
                                          ? AppTheme.aiPurple
                                          : AppTheme.primary)
                                      .withOpacity(0.28),
                                ),
                              ),
                              child: Text(
                                isFaculty
                                    ? "FACULTY • ${user?.facultyId ?? user?.id ?? ''}"
                                    : "STUDENT • Roll ${user?.rollNumber ?? user?.studentId ?? 'N/A'}",
                                style: AppTheme.monoCode(context).copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isFaculty
                                      ? AppTheme.aiPurple
                                      : AppTheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Details Card with 100% Dynamic Database Values
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "IDENTITY DETAILS",
                              style: AppTheme.labelUppercase(context),
                            ),
                            const SizedBox(height: 14),
                            if (isFaculty) ...[
                              _ProfileRow(
                                  label: "Faculty ID",
                                  value: user?.facultyId ??
                                      user?.id ??
                                      "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Email",
                                  value: user?.email.isNotEmpty == true
                                      ? user!.email
                                      : "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Mobile",
                                  value: user?.mobile.isNotEmpty == true
                                      ? user!.mobile
                                      : "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Department",
                                  value: user?.department ?? "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Designation",
                                  value: user?.designation ?? "Not available"),
                              const Divider(height: 18),
                              FutureBuilder<Map<String, String>>(
                                future: MongoDbService.getSubjectMap(
                                    forceRefresh: true),
                                builder: (context, snapshot) {
                                  final ids = user?.subjectsHandled ?? [];
                                  String displayValue = "None assigned";
                                  if (ids.isNotEmpty) {
                                    final subMap = snapshot.data ?? {};
                                    if (subMap.isEmpty &&
                                        snapshot.connectionState ==
                                            ConnectionState.waiting) {
                                      displayValue = "Loading subjects...";
                                    } else {
                                      final names = ids
                                          .map((id) {
                                            final trimmed = id.trim();
                                            return subMap[trimmed] ??
                                                subMap[trimmed.toLowerCase()] ??
                                                subMap[trimmed.toUpperCase()] ??
                                                trimmed;
                                          })
                                          .toSet()
                                          .toList();
                                      displayValue = names.join(", ");
                                    }
                                  }
                                  return _ProfileRow(
                                    label: "Assigned Subjects",
                                    value: displayValue,
                                  );
                                },
                              ),
                            ] else ...[
                              _ProfileRow(
                                  label: "Student ID",
                                  value: user?.studentId ??
                                      user?.id ??
                                      "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Roll Number",
                                  value: user?.rollNumber ?? "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Email",
                                  value: user?.email.isNotEmpty == true
                                      ? user!.email
                                      : "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Mobile",
                                  value: user?.mobile.isNotEmpty == true
                                      ? user!.mobile
                                      : "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Course",
                                  value: user?.course ?? "Not available"),
                              const Divider(height: 18),
                              _ProfileRow(
                                label: "Year & Division",
                                value: (user?.year != null ||
                                        user?.division != null)
                                    ? "${user?.year ?? ''} - Division ${user?.division ?? ''}"
                                        .trim()
                                    : "Not available",
                              ),
                              const Divider(height: 18),
                              _ProfileRow(
                                  label: "Department",
                                  value: user?.department ?? "Not available"),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Settings & Theme Menu
                      CustomCard(
                        isGlass: true,
                        borderRadius: AppTheme.radiusLg,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          children: [
                            _MenuTile(
                              icon: Icons.add_a_photo_outlined,
                              title: "Change Profile Photo",
                              onTap: () => _onChangePhoto(user),
                            ),
                            const Divider(height: 1),
                            _MenuTile(
                              icon: Icons.photo_library_outlined,
                              title: "Previous Photos",
                              onTap: () {
                                final userId = _resolveAvatarUserId(user);
                                if (userId.isEmpty) return;
                                showPreviousPhotosSheet(
                                  context,
                                  role: _resolveAvatarRole(user),
                                  userId: userId,
                                );
                              },
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: CategoryGradientCircle(
                                icon: Icons.palette_outlined,
                                colors: [AppTheme.primary, AppTheme.aiPurple],
                                size: 38,
                              ),
                              title: Text("Theme / Appearance",
                                  style: AppTheme.bodyMd(context).copyWith(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(themeLabel,
                                  style: AppTheme.bodySm(context)
                                      .copyWith(fontSize: 12)),
                              trailing: Icon(Icons.arrow_forward_ios,
                                  size: 14,
                                  color: AppTheme.getTextSecondary(context)),
                              onTap: () => _showThemeDialog(context),
                            ),
                            const Divider(height: 1),
                            _MenuTile(
                              icon: Icons.gavel_rounded,
                              title: "Terms & Conditions",
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const TermsConditionsScreen(
                                        isRegistrationFlow: false),
                                  ),
                                );
                              },
                            ),
                            const Divider(height: 1),
                            _MenuTile(
                              icon: Icons.info_outline_rounded,
                              title: "About ${AppConfig.appName}",
                              onTap: () {
                                Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => const AboutUsScreen()));
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      CustomButton(
                        text: "Log Out",
                        icon: Icons.logout_rounded,
                        isSecondary: true,
                        onPressed: () => _onLogout(context),
                      ),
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

class _ProfileRow extends StatelessWidget {
  final String label;
  final String value;

  const _ProfileRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTheme.bodySm(context).copyWith(fontSize: 13),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTheme.bodyMd(context).copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _MenuTile(
      {required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CategoryGradientCircle(
        icon: icon,
        colors: [AppTheme.primary, const Color(0xFF38BDF8)],
        size: 38,
      ),
      title: Text(title,
          style: AppTheme.bodyMd(context)
              .copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
      trailing: Icon(Icons.arrow_forward_ios,
          size: 14, color: AppTheme.getTextSecondary(context)),
      onTap: onTap,
    );
  }
}
