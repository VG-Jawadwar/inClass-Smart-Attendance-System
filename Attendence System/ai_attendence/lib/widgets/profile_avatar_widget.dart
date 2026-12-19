import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../config/app_theme.dart';
import '../services/profile_image_service.dart';
import 'custom_card.dart';
import 'daydream_animations.dart';
import 'daydream_widgets.dart';

/// Cached, low-memory Supabase Storage avatar with stale-while-revalidate
/// updates and frosted initials fallback.
class ProfileAvatarWidget extends StatefulWidget {
  final String role;
  final String userId;
  final double radius;
  final String fallbackName;
  final VoidCallback? onTap;
  final bool showEditBadge;
  final bool isUploading;
  final ProfileImageService? service;
  final Color? accentColor;

  const ProfileAvatarWidget({
    super.key,
    required this.role,
    required this.userId,
    required this.fallbackName,
    this.radius = 28,
    this.onTap,
    this.showEditBadge = false,
    this.isUploading = false,
    this.service,
    this.accentColor,
  });

  @override
  State<ProfileAvatarWidget> createState() => _ProfileAvatarWidgetState();
}

class _ProfileAvatarWidgetState extends State<ProfileAvatarWidget> {
  late final ProfileImageService _service;
  String? _imageUrl;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ProfileImageService();
    _imageUrl = ProfileImageService.getMemoryCachedUrl(
      role: widget.role,
      userId: widget.userId,
    );
    ProfileImageService.avatarChangeVersion.addListener(_onAvatarChanged);
    _loadAvatar();
  }

  @override
  void didUpdateWidget(covariant ProfileAvatarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role || oldWidget.userId != widget.userId) {
      _imageUrl = ProfileImageService.getMemoryCachedUrl(
        role: widget.role,
        userId: widget.userId,
      );
      _loadAvatar();
    }
  }

  @override
  void dispose() {
    ProfileImageService.avatarChangeVersion.removeListener(_onAvatarChanged);
    super.dispose();
  }

  void _onAvatarChanged() {
    _loadAvatar(forceRefresh: false);
  }

  Future<void> _loadAvatar({bool forceRefresh = true}) async {
    if (widget.userId.trim().isEmpty) return;

    final cached = await _service.getCachedProfileImageUrl(
      role: widget.role,
      userId: widget.userId,
    );
    if (mounted && cached != null && cached != _imageUrl) {
      setState(() => _imageUrl = cached);
    }

    if (forceRefresh) {
      final latest = await _service.getLatestProfileImageUrl(
        role: widget.role,
        userId: widget.userId,
        forceRefresh: true,
      );
      if (mounted && latest != null && latest != _imageUrl) {
        setState(() => _imageUrl = latest);
      }
    }
  }

  String _initialsFromName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'US';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.substring(0, trimmed.length >= 2 ? 2 : 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark(context);
    final size = widget.radius * 2;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (size * dpr).round().clamp(64, 1024);
    final initials = _initialsFromName(widget.fallbackName);

    final localBytes = ProfileImageService.getMemoryCachedBytes(
      role: widget.role,
      userId: widget.userId,
    );

    Widget avatarContent;
    if (localBytes != null && localBytes.isNotEmpty) {
      avatarContent = Image.memory(
        localBytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
      );
    } else if (_imageUrl != null && _imageUrl!.isNotEmpty) {
      avatarContent = CachedSupabaseAvatarImage(
        key: ValueKey(_imageUrl),
        url: _imageUrl!,
        service: _service,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: cachePx,
        cacheHeight: cachePx,
        placeholder: _ShimmerAvatarPlaceholder(
          size: size,
          initials: initials,
          accentColor: widget.accentColor,
        ),
        errorWidget: _InitialsFallback(
          initials: initials,
          size: size,
          accentColor: widget.accentColor,
        ),
      );
    } else {
      avatarContent = _InitialsFallback(
        initials: initials,
        size: size,
        accentColor: widget.accentColor,
      );
    }

    Widget avatarCircle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark
            ? AppTheme.surfaceDark.withOpacity(0.65)
            : Colors.white.withOpacity(0.60),
        border: Border.all(
          color: dark
              ? Colors.white.withOpacity(0.20)
              : Colors.white.withOpacity(0.85),
          width: 1.5,
        ),
        boxShadow: AppTheme.shadowCardResting(dark),
      ),
      child: ClipOval(child: avatarContent),
    );

    if (widget.isUploading) {
      avatarCircle = Stack(
        alignment: Alignment.center,
        children: [
          avatarCircle,
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withOpacity(0.38),
            ),
            child: const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (widget.showEditBadge) {
      avatarCircle = Stack(
        clipBehavior: Clip.none,
        children: [
          avatarCircle,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: AppTheme.shadowMicro(dark),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ],
      );
    }

    if (widget.onTap != null) {
      return SpringPressScale(
        onTap: widget.onTap,
        pressedScale: 0.94,
        child: avatarCircle,
      );
    }

    return avatarCircle;
  }
}

class _InitialsFallback extends StatelessWidget {
  final String initials;
  final double size;
  final Color? accentColor;

  const _InitialsFallback({
    required this.initials,
    required this.size,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: AppTheme.labelMd(
          context,
          color: accentColor ?? AppTheme.primary,
        ).copyWith(fontSize: size * 0.30),
      ),
    );
  }
}

class _ShimmerAvatarPlaceholder extends StatefulWidget {
  final double size;
  final String initials;
  final Color? accentColor;

  const _ShimmerAvatarPlaceholder({
    required this.size,
    required this.initials,
    this.accentColor,
  });

  @override
  State<_ShimmerAvatarPlaceholder> createState() =>
      _ShimmerAvatarPlaceholderState();
}

class _ShimmerAvatarPlaceholderState extends State<_ShimmerAvatarPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Container(
          width: widget.size,
          height: widget.size,
          color: AppTheme.primary.withOpacity(0.08 + (_ctrl.value * 0.12)),
          alignment: Alignment.center,
          child: Text(
            widget.initials,
            style: AppTheme.labelMd(
              context,
              color: (widget.accentColor ?? AppTheme.primary).withOpacity(0.6),
            ).copyWith(fontSize: widget.size * 0.28),
          ),
        );
      },
    );
  }
}

/// Opens a Soft Glass Camera / Gallery chooser and uploads the chosen profile
/// photo directly to Supabase Storage (`avatars`).
Future<String?> showProfilePhotoPickerSheet(
  BuildContext context, {
  required String role,
  required String userId,
  ProfileImageService? service,
  VoidCallback? onUploadStarted,
  VoidCallback? onUploadFinished,
}) async {
  final dark = AppTheme.isDark(context);
  final picker = ImagePicker();
  final imageService = service ?? ProfileImageService();

  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ClipRRect(
      borderRadius:
          const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          decoration: BoxDecoration(
            color: dark
                ? const Color(0xFF151E30).withOpacity(0.90)
                : Colors.white.withOpacity(0.88),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusXl),
            ),
            border: Border.all(color: AppTheme.getBorder(context)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.getTextSecondary(context).withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const EyebrowHeadline(
                  eyebrow: "PROFILE PHOTO",
                  title: "Update Picture",
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: GlassSecondaryTile(
                        icon: Icons.camera_alt_outlined,
                        label: "Take Photo",
                        iconColor: AppTheme.primary,
                        onTap: () => Navigator.pop(ctx, ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GlassSecondaryTile(
                        icon: Icons.photo_library_outlined,
                        label: "Choose Gallery",
                        iconColor: AppTheme.presentGreen,
                        onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  if (source == null) return null;

  try {
    final picked = await picker.pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
    );
    if (picked == null) return null;

    onUploadStarted?.call();
    final newUrl = await imageService.uploadProfileImage(
      role: role,
      userId: userId,
      pickedFile: picked,
    );

    // Stop upload spinner immediately once upload completes
    onUploadFinished?.call();

    if (context.mounted && newUrl.isNotEmpty) {
      final memBytes = ProfileImageService.getMemoryCachedBytes(
        role: role,
        userId: userId,
      );
      if (memBytes != null && memBytes.isNotEmpty) {
        precacheImage(MemoryImage(memBytes), context).catchError((_) {});
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Profile photo updated successfully ✓"),
          backgroundColor: AppTheme.presentGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return newUrl;
  } on ProfileImageException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppTheme.absentRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return null;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Could not update profile photo: $e"),
          backgroundColor: AppTheme.absentRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return null;
  } finally {
    onUploadFinished?.call();
  }
}

/// Shows a bottom sheet with all previous profile photos from Supabase Storage
/// (`history.skip(1)`) and full-screen tap-to-preview support.
Future<void> showPreviousPhotosSheet(
  BuildContext context, {
  required String role,
  required String userId,
  ProfileImageService? service,
}) async {
  final dark = AppTheme.isDark(context);
  final imageService = service ?? ProfileImageService();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ClipRRect(
      borderRadius:
          const BorderRadius.vertical(top: Radius.circular(AppTheme.radiusXl)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          height: MediaQuery.of(ctx).size.height * 0.65,
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
          decoration: BoxDecoration(
            color: dark
                ? const Color(0xFF151E30).withOpacity(0.92)
                : Colors.white.withOpacity(0.90),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppTheme.radiusXl),
            ),
            border: Border.all(color: AppTheme.getBorder(context)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.getTextSecondary(context).withOpacity(0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const EyebrowHeadline(
                      eyebrow: "AVATAR ARCHIVE",
                      title: "Previous Photos",
                    ),
                    GlassIconButton(
                      icon: Icons.close_rounded,
                      onTap: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: FutureBuilder<List<ProfileImageItem>>(
                    future: imageService.fetchProfileImageHistory(
                      role: role,
                      userId: userId,
                    ),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const DaydreamPulseLoader(
                          message: "Loading photo history...",
                        );
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            "Unable to load previous photos right now.",
                            style: AppTheme.bodySm(context),
                          ),
                        );
                      }

                      final allItems = snapshot.data ?? const [];

                      if (allItems.isEmpty) {
                        return Center(
                          child: CustomCard(
                            isGlass: true,
                            borderRadius: AppTheme.radiusLg,
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CategoryGradientCircle(
                                  icon: Icons.photo_library_outlined,
                                  colors: [AppTheme.primary, AppTheme.aiPurple],
                                  size: 50,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  "No Photos Uploaded Yet",
                                  style: AppTheme.headlineMd(context)
                                      .copyWith(fontSize: 16),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Upload your first profile photo to start your photo history.",
                                  textAlign: TextAlign.center,
                                  style: AppTheme.bodySm(context),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.80,
                        ),
                        itemCount: allItems.length,
                        itemBuilder: (context, index) {
                          final item = allItems[index];
                          final isCurrent = index == 0;
                          final dateStr =
                              DateFormat('dd MMM yy').format(item.uploadedAt);

                          return GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => _FullScreenAvatarPreview(
                                    item: item,
                                  ),
                                ),
                              );
                            },
                            child: CustomCard(
                              isGlass: true,
                              borderRadius: AppTheme.radiusSm,
                              padding: const EdgeInsets.all(6),
                              borderColor: isCurrent
                                  ? AppTheme.primary.withOpacity(0.55)
                                  : null,
                              child: Column(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: CachedSupabaseAvatarImage(
                                        url: item.url,
                                        storagePath: item.path,
                                        service: imageService,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        cacheWidth: 240,
                                        cacheHeight: 240,
                                        placeholder: Container(
                                          color: AppTheme.primary
                                              .withOpacity(0.06),
                                          child: const Center(
                                            child: SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppTheme.primary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        errorWidget: Container(
                                          color: AppTheme.primary
                                              .withOpacity(0.10),
                                          child: const Icon(
                                            Icons.broken_image_outlined,
                                            color: AppTheme.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    isCurrent ? "Current • $dateStr" : dateStr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.captionStyle(
                                      context,
                                      color: isCurrent
                                          ? AppTheme.primary
                                          : null,
                                    ).copyWith(fontSize: 9.5),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _FullScreenAvatarPreview extends StatelessWidget {
  final ProfileImageItem item;

  const _FullScreenAvatarPreview({required this.item});

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('dd MMM yyyy • hh:mm a').format(item.uploadedAt);

    return DaydreamBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              DaydreamTopBar(
                eyebrow: "ARCHIVED PHOTO",
                title: dateStr,
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppTheme.radiusXl),
                      child: InteractiveViewer(
                        child: CachedSupabaseAvatarImage(
                          url: item.url,
                          storagePath: item.path,
                          service: ProfileImageService(),
                          fit: BoxFit.contain,
                          placeholder: const Center(
                            child: CircularProgressIndicator(
                              color: AppTheme.primary,
                            ),
                          ),
                          errorWidget: const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 48,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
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

/// Pure-Dart + Supabase Storage fallback image renderer that avoids `sqflite`
/// method channels so avatars and history grids render reliably across builds.
class CachedSupabaseAvatarImage extends StatefulWidget {
  final String url;
  final String? storagePath;
  final ProfileImageService service;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int? cacheWidth;
  final int? cacheHeight;
  final Widget placeholder;
  final Widget errorWidget;

  const CachedSupabaseAvatarImage({
    super.key,
    required this.url,
    required this.service,
    required this.placeholder,
    required this.errorWidget,
    this.storagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.cacheHeight,
  });

  @override
  State<CachedSupabaseAvatarImage> createState() =>
      _CachedSupabaseAvatarImageState();
}

class _CachedSupabaseAvatarImageState extends State<CachedSupabaseAvatarImage> {
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  @override
  void didUpdateWidget(covariant CachedSupabaseAvatarImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.storagePath != widget.storagePath) {
      _initAndLoad();
    }
  }

  void _initAndLoad() {
    final cached = ProfileImageService.getCachedImageBytesSync(
      url: widget.url,
      storagePath: widget.storagePath,
    );
    if (cached != null && cached.isNotEmpty) {
      _bytes = cached;
      _loading = false;
      return;
    }

    _bytes = null;
    _loading = true;
    _fetch();
  }

  Future<void> _fetch() async {
    final fetched = await widget.service.loadImageBytes(
      url: widget.url,
      storagePath: widget.storagePath,
    );
    if (!mounted) return;
    setState(() {
      _bytes = fetched;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_bytes != null && _bytes!.isNotEmpty) {
      return Image.memory(
        _bytes!,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        cacheWidth: widget.cacheWidth,
        cacheHeight: widget.cacheHeight,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => widget.errorWidget,
      );
    }
    if (_loading) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: widget.placeholder,
      );
    }
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: widget.errorWidget,
    );
  }
}
