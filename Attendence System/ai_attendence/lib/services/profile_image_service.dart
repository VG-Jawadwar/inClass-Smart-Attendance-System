import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileImageException implements Exception {
  final String message;
  const ProfileImageException(this.message);

  @override
  String toString() => message;
}

class CompressedAvatarData {
  final Uint8List bytes;
  final String extension;
  final String contentType;

  const CompressedAvatarData({
    required this.bytes,
    required this.extension,
    required this.contentType,
  });
}

class ProfileImageItem {
  final String url;
  final String path;
  final String fileName;
  final DateTime uploadedAt;

  const ProfileImageItem({
    required this.url,
    required this.path,
    required this.fileName,
    required this.uploadedAt,
  });
}

class StoredAvatarEntry {
  final String name;
  final String? createdAt;
  final bool isPlaceholder;

  const StoredAvatarEntry({
    required this.name,
    this.createdAt,
    this.isPlaceholder = false,
  });
}

/// Abstract storage adapter so Supabase Storage can be mocked cleanly in tests.
abstract class ProfileImageStorageClient {
  Future<void> uploadBinary({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required String cacheControl,
    required bool upsert,
  });

  String getPublicUrl({
    required String bucket,
    required String path,
  });

  Future<String> getAccessibleUrl({
    required String bucket,
    required String path,
  });

  Future<Uint8List?> downloadBytes({
    required String bucket,
    required String path,
  });

  Future<List<StoredAvatarEntry>> listFiles({
    required String bucket,
    required String folderPath,
    required int limit,
  });
}

class SupabaseProfileImageStorageClient implements ProfileImageStorageClient {
  SupabaseClient? _tryClient() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> uploadBinary({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required String cacheControl,
    required bool upsert,
  }) async {
    final client = _tryClient();
    if (client == null) {
      throw const ProfileImageException(
        'Supabase is not configured. Please update SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in .env.',
      );
    }
    await client.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            cacheControl: cacheControl,
            upsert: upsert,
          ),
        );
  }

  @override
  String getPublicUrl({
    required String bucket,
    required String path,
  }) {
    final client = _tryClient();
    if (client == null) return '';
    return client.storage.from(bucket).getPublicUrl(path);
  }

  @override
  Future<String> getAccessibleUrl({
    required String bucket,
    required String path,
  }) async {
    final client = _tryClient();
    if (client == null) return '';
    try {
      final signed = await client.storage
          .from(bucket)
          .createSignedUrl(path, 60 * 60 * 24 * 7);
      if (signed.isNotEmpty) return signed;
    } catch (e) {
      debugPrint(
          '[ProfileImageService] createSignedUrl fallback to public: $e');
    }
    return getPublicUrl(bucket: bucket, path: path);
  }

  @override
  Future<Uint8List?> downloadBytes({
    required String bucket,
    required String path,
  }) async {
    final client = _tryClient();
    if (client == null) return null;
    try {
      final bytes = await client.storage.from(bucket).download(path);
      if (bytes.isNotEmpty) return bytes;
    } catch (e) {
      debugPrint('[ProfileImageService] downloadBytes failed for $path: $e');
    }
    return null;
  }

  @override
  Future<List<StoredAvatarEntry>> listFiles({
    required String bucket,
    required String folderPath,
    required int limit,
  }) async {
    final client = _tryClient();
    if (client == null) return const [];

    final files = await client.storage.from(bucket).list(
          path: folderPath,
          searchOptions: SearchOptions(
            limit: limit,
            sortBy: const SortBy(column: 'name', order: 'desc'),
          ),
        );

    return files
        .map(
          (f) => StoredAvatarEntry(
            name: f.name,
            createdAt: f.createdAt,
            isPlaceholder: f.id == null && f.name == '.emptyFolderPlaceholder',
          ),
        )
        .toList();
  }
}

/// Direct Flutter-to-Supabase Storage profile image service with:
/// - WebP/JPEG compression (`512x512`, quality 75 -> fallback 55 if > 500 KB, reject > 2 MB)
/// - Immutable path history (`{role}/{userId}/avatar_{utcTimestampMs}.{ext}`)
/// - `SharedPreferences` + in-memory stale-while-revalidate URL caching
class ProfileImageService {
  static const String bucketName = 'avatars';
  static const String immutableCacheControl = '31536000';
  static const int maxTargetBytes = 500 * 1024; // 500 KB
  static const int hardMaxBytes = 2 * 1024 * 1024; // 2 MB

  static final Map<String, String> _memoryUrlCache = <String, String>{};
  static final Map<String, Uint8List> _memoryBytesCache = <String, Uint8List>{};
  static final Map<String, Uint8List> _urlBytesCache = <String, Uint8List>{};
  static final Map<String, Uint8List> _pathBytesCache = <String, Uint8List>{};
  static final Map<String, String> _urlToPathCache = <String, String>{};
  static final ValueNotifier<int> avatarChangeVersion = ValueNotifier<int>(0);

  final ProfileImageStorageClient _storage;

  ProfileImageService({ProfileImageStorageClient? storage})
      : _storage = storage ?? SupabaseProfileImageStorageClient();

  static String normalizeRole(String role) {
    final lower = role.trim().toLowerCase();
    return lower == 'faculty' ? 'faculty' : 'student';
  }

  static String sanitizeUserId(String userId) {
    return userId.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  static String cacheKey({required String role, required String userId}) {
    final r = normalizeRole(role);
    final u = sanitizeUserId(userId);
    return 'avatar_latest_url_${r}_$u';
  }

  static String folderPath({required String role, required String userId}) {
    return '${normalizeRole(role)}/${sanitizeUserId(userId)}';
  }

  static String buildStoragePath({
    required String role,
    required String userId,
    int? utcTimestampMs,
    String extension = 'webp',
  }) {
    final ts = utcTimestampMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    final cleanExt = extension.replaceAll('.', '').toLowerCase();
    return '${folderPath(role: role, userId: userId)}/avatar_$ts.$cleanExt';
  }

  static bool isSupportedImageFileName(String name) {
    final lower = name.trim().toLowerCase();
    if (lower.isEmpty || lower == '.emptyfolderplaceholder') return false;
    return lower.endsWith('.webp') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.heic');
  }

  static DateTime parseUploadedAt(String fileName, {String? createdAt}) {
    final match = RegExp(r'avatar_(\d+)\.').firstMatch(fileName);
    if (match != null) {
      final ms = int.tryParse(match.group(1)!);
      if (ms != null && ms > 0) {
        return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toLocal();
      }
    }
    if (createdAt != null && createdAt.isNotEmpty) {
      final parsed = DateTime.tryParse(createdAt);
      if (parsed != null) return parsed.toLocal();
    }
    return DateTime.now();
  }

  static String? getMemoryCachedUrl({
    required String role,
    required String userId,
  }) {
    if (userId.trim().isEmpty) return null;
    final val = _memoryUrlCache[cacheKey(role: role, userId: userId)];
    return (val != null && val.isNotEmpty) ? val : null;
  }

  static Uint8List? getMemoryCachedBytes({
    required String role,
    required String userId,
  }) {
    if (userId.trim().isEmpty) return null;
    return _memoryBytesCache[cacheKey(role: role, userId: userId)];
  }

  static Uint8List? getCachedImageBytesSync({
    required String url,
    String? storagePath,
  }) {
    final effectivePath = storagePath ?? _urlToPathCache[url];
    if (effectivePath != null && _pathBytesCache.containsKey(effectivePath)) {
      return _pathBytesCache[effectivePath];
    }
    if (url.isNotEmpty && _urlBytesCache.containsKey(url)) {
      return _urlBytesCache[url];
    }
    return null;
  }

  @visibleForTesting
  static void clearMemoryCache() {
    _memoryUrlCache.clear();
    _memoryBytesCache.clear();
    _urlBytesCache.clear();
    _pathBytesCache.clear();
    _urlToPathCache.clear();
  }

  /// Compresses an [XFile] to max 512x512 (`quality: 75`), preferring WebP with
  /// automatic JPEG fallback, re-compressing at `quality: 55` if still > 500 KB,
  /// and rejecting payloads > 2 MB.
  Future<CompressedAvatarData> compressImage(
    XFile pickedFile, {
    Future<Uint8List?> Function(
            String path, CompressFormat format, int quality)?
        compressOverride,
  }) async {
    Future<Uint8List?> runCompress(
      String path,
      CompressFormat format,
      int quality,
    ) async {
      if (compressOverride != null) {
        return compressOverride(path, format, quality);
      }
      return FlutterImageCompress.compressWithFile(
        path,
        minWidth: 512,
        minHeight: 512,
        quality: quality,
        autoCorrectionAngle: true,
        format: format,
      );
    }

    CompressFormat selectedFormat = CompressFormat.webp;
    Uint8List? compressed;

    try {
      compressed = await runCompress(pickedFile.path, CompressFormat.webp, 75);
    } catch (_) {
      compressed = null;
    }

    if (compressed == null || compressed.isEmpty) {
      selectedFormat = CompressFormat.jpeg;
      try {
        compressed =
            await runCompress(pickedFile.path, CompressFormat.jpeg, 75);
      } catch (_) {
        compressed = null;
      }
    }

    // Fallback to raw bytes if platform compressor returned null (e.g. desktop test)
    Uint8List finalBytes;
    if (compressed == null || compressed.isEmpty) {
      final rawBytes = await pickedFile.readAsBytes();
      final lower = pickedFile.path.toLowerCase();
      selectedFormat =
          lower.endsWith('.webp') ? CompressFormat.webp : CompressFormat.jpeg;
      finalBytes = rawBytes;
    } else {
      finalBytes = compressed;
    }

    if (finalBytes.lengthInBytes > maxTargetBytes) {
      try {
        final smaller = await runCompress(pickedFile.path, selectedFormat, 55);
        if (smaller != null && smaller.isNotEmpty) {
          finalBytes = smaller;
        }
      } catch (_) {}
    }

    if (finalBytes.lengthInBytes > hardMaxBytes) {
      throw const ProfileImageException(
        'Selected image is larger than 2 MB after compression. Please choose a smaller photo.',
      );
    }

    final isWebp = selectedFormat == CompressFormat.webp;
    return CompressedAvatarData(
      bytes: finalBytes,
      extension: isWebp ? 'webp' : 'jpg',
      contentType: isWebp ? 'image/webp' : 'image/jpeg',
    );
  }

  /// Compresses and uploads an immutable profile image to Supabase Storage `avatars`
  /// and updates local cache immediately.
  Future<String> uploadProfileImage({
    required String role,
    required String userId,
    required XFile pickedFile,
  }) async {
    if (userId.trim().isEmpty) {
      throw const ProfileImageException(
        'User ID is required before uploading a profile photo.',
      );
    }

    final compressed = await compressImage(pickedFile);
    final storagePath = buildStoragePath(
      role: role,
      userId: userId,
      extension: compressed.extension,
    );

    try {
      await _storage.uploadBinary(
        bucket: bucketName,
        path: storagePath,
        bytes: compressed.bytes,
        contentType: compressed.contentType,
        cacheControl: immutableCacheControl,
        upsert: false,
      );
    } on StorageException catch (e) {
      throw ProfileImageException(
        e.message.isNotEmpty
            ? 'Upload failed: ${e.message}'
            : 'Unable to upload profile image to storage.',
      );
    } on SocketException {
      throw const ProfileImageException(
        'No internet connection. Please try uploading again when online.',
      );
    }

    // Cache compressed bytes immediately so UI updates without network flicker
    _memoryBytesCache[cacheKey(role: role, userId: userId)] = compressed.bytes;

    final accessibleUrl = await _storage.getAccessibleUrl(
      bucket: bucketName,
      path: storagePath,
    );

    _putBytesInCache(
      url: accessibleUrl,
      path: storagePath,
      bytes: compressed.bytes,
    );

    if (accessibleUrl.isNotEmpty) {
      await _saveCachedUrl(role: role, userId: userId, url: accessibleUrl);
      await _appendLocalHistoryItem(
        role: role,
        userId: userId,
        item: ProfileImageItem(
          url: accessibleUrl,
          path: storagePath,
          fileName: storagePath.split('/').last,
          uploadedAt: parseUploadedAt(storagePath.split('/').last),
        ),
      );
    }
    avatarChangeVersion.value++;

    return accessibleUrl;
  }

  static String _historyKey({required String role, required String userId}) {
    return 'avatar_history_${normalizeRole(role)}_${sanitizeUserId(userId)}';
  }

  Future<void> _appendLocalHistoryItem({
    required String role,
    required String userId,
    required ProfileImageItem item,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _historyKey(role: role, userId: userId);
      final existingRaw = prefs.getStringList(key) ?? const <String>[];
      final decoded = <Map<String, dynamic>>[];
      for (final raw in existingRaw) {
        try {
          final map = jsonDecode(raw);
          if (map is Map<String, dynamic> && map['path'] != item.path) {
            decoded.add(map);
          }
        } catch (_) {}
      }
      decoded.insert(0, {
        'url': item.url,
        'path': item.path,
        'fileName': item.fileName,
        'uploadedAt': item.uploadedAt.toUtc().toIso8601String(),
      });
      await prefs.setStringList(
        key,
        decoded.take(20).map(jsonEncode).toList(),
      );
    } catch (e) {
      debugPrint('[ProfileImageService] Local history save failed: $e');
    }
  }

  Future<List<ProfileImageItem>> _readLocalHistory({
    required String role,
    required String userId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _historyKey(role: role, userId: userId);
      final rawList = prefs.getStringList(key) ?? const <String>[];
      final items = <ProfileImageItem>[];
      for (final raw in rawList) {
        try {
          final map = jsonDecode(raw);
          if (map is Map<String, dynamic>) {
            final url = map['url']?.toString() ?? '';
            var path = map['path']?.toString() ?? '';
            final fileName = map['fileName']?.toString() ?? '';
            if (path.isEmpty && fileName.isNotEmpty) {
              path = '${folderPath(role: role, userId: userId)}/$fileName';
            }
            final ts = DateTime.tryParse(map['uploadedAt']?.toString() ?? '');
            if (url.isNotEmpty && fileName.isNotEmpty) {
              if (path.isNotEmpty) {
                _urlToPathCache[url] = path;
              }
              items.add(
                ProfileImageItem(
                  url: url,
                  path: path,
                  fileName: fileName,
                  uploadedAt: (ts ?? DateTime.now()).toLocal(),
                ),
              );
            }
          }
        } catch (_) {}
      }
      return items;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveCachedUrl({
    required String role,
    required String userId,
    required String url,
  }) async {
    final key = cacheKey(role: role, userId: userId);
    _memoryUrlCache[key] = url;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, url);
    } catch (e) {
      debugPrint('[ProfileImageService] Cache save failed: $e');
    }
  }

  /// Returns cached URL immediately from memory or `SharedPreferences`.
  Future<String?> getCachedProfileImageUrl({
    required String role,
    required String userId,
  }) async {
    if (userId.trim().isEmpty) return null;
    final mem = getMemoryCachedUrl(role: role, userId: userId);
    if (mem != null) return mem;

    try {
      final prefs = await SharedPreferences.getInstance();
      final key = cacheKey(role: role, userId: userId);
      final cached = prefs.getString(key);
      if (cached != null && cached.isNotEmpty) {
        _memoryUrlCache[key] = cached;
        return cached;
      }
    } catch (e) {
      debugPrint('[ProfileImageService] Cache read failed: $e');
    }
    return null;
  }

  /// Fetches all uploaded profile images for a user ordered newest-first.
  Future<List<ProfileImageItem>> fetchProfileImageHistory({
    required String role,
    required String userId,
    int limit = 20,
  }) async {
    if (userId.trim().isEmpty) return const [];

    final folder = folderPath(role: role, userId: userId);
    final byPath = <String, ProfileImageItem>{};

    // Load local fallback history first
    for (final local in await _readLocalHistory(role: role, userId: userId)) {
      byPath[local.path] = local;
    }

    // Fetch live folder listing from Supabase Storage and resolve accessible URLs
    try {
      final entries = await _storage.listFiles(
        bucket: bucketName,
        folderPath: folder,
        limit: limit,
      );

      for (final entry in entries) {
        if (entry.isPlaceholder || !isSupportedImageFileName(entry.name)) {
          continue;
        }
        final fullPath = entry.name.startsWith('$folder/')
            ? entry.name
            : '$folder/${entry.name}';
        final url = await _storage.getAccessibleUrl(
          bucket: bucketName,
          path: fullPath,
        );
        if (url.isEmpty) continue;
        _urlToPathCache[url] = fullPath;
        byPath[fullPath] = ProfileImageItem(
          url: url,
          path: fullPath,
          fileName: entry.name.split('/').last,
          uploadedAt: parseUploadedAt(entry.name, createdAt: entry.createdAt),
        );
      }
    } catch (e) {
      debugPrint(
          '[ProfileImageService] listFiles error (using local history): $e');
    }

    final items = byPath.values.toList();
    items.sort((a, b) {
      final timeCmp = b.uploadedAt.compareTo(a.uploadedAt);
      if (timeCmp != 0) return timeCmp;
      return b.fileName.compareTo(a.fileName);
    });

    if (items.isNotEmpty) {
      await _saveCachedUrl(role: role, userId: userId, url: items.first.url);
    }

    return items;
  }

  /// Stale-while-revalidate latest avatar URL lookup.
  Future<String?> getLatestProfileImageUrl({
    required String role,
    required String userId,
    bool forceRefresh = false,
  }) async {
    if (userId.trim().isEmpty) return null;

    final cached = await getCachedProfileImageUrl(role: role, userId: userId);
    if (!forceRefresh && cached != null && cached.isNotEmpty) {
      return cached;
    }

    try {
      final history = await fetchProfileImageHistory(
        role: role,
        userId: userId,
        limit: 5,
      );
      if (history.isNotEmpty) {
        return history.first.url;
      }
      return cached;
    } catch (e) {
      debugPrint('[ProfileImageService] getLatestProfileImageUrl fallback: $e');
      return cached;
    }
  }

  static String? extractStoragePathFromUrl(String url) {
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    const marker = '/object/';
    final idx = uri.path.indexOf(marker);
    if (idx == -1) return null;
    final after = uri.path.substring(idx + marker.length);
    final segments = after.split('/').where((s) => s.isNotEmpty).toList();
    // Format: [public|sign|authenticated, avatars, role, userId, file]
    if (segments.length >= 3 && segments[1] == bucketName) {
      return segments.sublist(2).join('/');
    }
    if (segments.length >= 2 && segments[0] == bucketName) {
      return segments.sublist(1).join('/');
    }
    return null;
  }

  static bool _looksLikeImageBytes(Uint8List bytes, {String? contentType}) {
    if (bytes.isEmpty) return false;
    final ct = contentType?.toLowerCase() ?? '';
    if (ct.contains('application/json') || ct.contains('text/html')) {
      return false;
    }
    final first = bytes.first;
    // Reject obvious JSON ('{') or HTML ('<') error responses
    if (first == 0x7B || first == 0x3C) return false;
    return true;
  }

  static File? _tempCacheFileForKey(String key) {
    try {
      final safeName = key.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final dir =
          Directory('${Directory.systemTemp.path}/ai_attendance_avatars');
      return File('${dir.path}/$safeName');
    } catch (_) {
      return null;
    }
  }

  static void _putBytesInCache({
    String? url,
    String? path,
    required Uint8List bytes,
  }) {
    if (bytes.isEmpty) return;
    if (url != null && url.isNotEmpty) {
      if (_urlBytesCache.length >= 40) {
        _urlBytesCache.remove(_urlBytesCache.keys.first);
      }
      _urlBytesCache[url] = bytes;
    }
    if (path != null && path.isNotEmpty) {
      if (_pathBytesCache.length >= 40) {
        _pathBytesCache.remove(_pathBytesCache.keys.first);
      }
      _pathBytesCache[path] = bytes;
      if (url != null && url.isNotEmpty) {
        _urlToPathCache[url] = path;
      }
    }

    final diskKey = (path != null && path.isNotEmpty)
        ? path
        : (url != null && url.isNotEmpty ? 'url_${url.hashCode}' : '');
    if (diskKey.isNotEmpty) {
      final file = _tempCacheFileForKey(diskKey);
      if (file != null) {
        try {
          if (!file.parent.existsSync()) {
            file.parent.createSync(recursive: true);
          }
          file.writeAsBytes(bytes, flush: false).catchError((_) => file);
        } catch (_) {}
      }
    }
  }

  /// Loads avatar bytes from memory, disk cache, HTTP URL, or direct Supabase
  /// Storage download fallback — completely bypassing `sqflite`.
  Future<Uint8List?> loadImageBytes({
    required String url,
    String? storagePath,
    Future<http.Response> Function(Uri uri)? httpGetOverride,
  }) async {
    final effectivePath =
        storagePath ?? _urlToPathCache[url] ?? extractStoragePathFromUrl(url);

    // 1. Check in-memory cache
    final mem = getCachedImageBytesSync(url: url, storagePath: effectivePath);
    if (mem != null && mem.isNotEmpty) return mem;

    // 2. Check temp disk cache (pure dart:io, no sqflite)
    final diskKey = (effectivePath != null && effectivePath.isNotEmpty)
        ? effectivePath
        : (url.isNotEmpty ? 'url_${url.hashCode}' : '');
    if (diskKey.isNotEmpty) {
      try {
        final file = _tempCacheFileForKey(diskKey);
        if (file != null && await file.exists()) {
          final diskBytes = await file.readAsBytes();
          if (_looksLikeImageBytes(diskBytes)) {
            _putBytesInCache(url: url, path: effectivePath, bytes: diskBytes);
            return diskBytes;
          }
        }
      } catch (_) {}
    }

    final getFn = httpGetOverride ?? ((Uri uri) => http.get(uri));

    // 3. Fetch directly from signed/public URL
    if (url.isNotEmpty) {
      try {
        final uri = Uri.tryParse(url);
        if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
          final res = await getFn(uri).timeout(const Duration(seconds: 12));
          if (res.statusCode == 200 &&
              _looksLikeImageBytes(
                res.bodyBytes,
                contentType: res.headers['content-type'],
              )) {
            _putBytesInCache(
              url: url,
              path: effectivePath,
              bytes: res.bodyBytes,
            );
            return res.bodyBytes;
          }
        }
      } catch (e) {
        debugPrint('[ProfileImageService] HTTP fetch failed: $e');
      }
    }

    // 4. Fallback: direct Supabase Storage authenticated/SDK download or fresh signed URL
    if (effectivePath != null && effectivePath.isNotEmpty) {
      try {
        final downloaded = await _storage.downloadBytes(
          bucket: bucketName,
          path: effectivePath,
        );
        if (downloaded != null && _looksLikeImageBytes(downloaded)) {
          _putBytesInCache(
            url: url,
            path: effectivePath,
            bytes: downloaded,
          );
          return downloaded;
        }
      } catch (e) {
        debugPrint('[ProfileImageService] downloadBytes fallback failed: $e');
      }

      try {
        final freshUrl = await _storage.getAccessibleUrl(
          bucket: bucketName,
          path: effectivePath,
        );
        if (freshUrl.isNotEmpty && freshUrl != url) {
          final uri = Uri.tryParse(freshUrl);
          if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
            final res = await getFn(uri).timeout(const Duration(seconds: 12));
            if (res.statusCode == 200 &&
                _looksLikeImageBytes(
                  res.bodyBytes,
                  contentType: res.headers['content-type'],
                )) {
              _putBytesInCache(
                url: freshUrl,
                path: effectivePath,
                bytes: res.bodyBytes,
              );
              return res.bodyBytes;
            }
          }
        }
      } catch (_) {}
    }

    return null;
  }
}
