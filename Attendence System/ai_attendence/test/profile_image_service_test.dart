import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_attendance_system/services/profile_image_service.dart';
import 'package:ai_attendance_system/widgets/profile_avatar_widget.dart';

class _FakeStorageClient implements ProfileImageStorageClient {
  final List<Map<String, dynamic>> uploads = [];
  final Map<String, List<StoredAvatarEntry>> folders = {};
  final Map<String, Uint8List> storedBytes = {};

  @override
  Future<void> uploadBinary({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required String cacheControl,
    required bool upsert,
  }) async {
    uploads.add({
      'bucket': bucket,
      'path': path,
      'bytes': bytes,
      'contentType': contentType,
      'cacheControl': cacheControl,
      'upsert': upsert,
    });
    storedBytes['$bucket/$path'] = bytes;
    final parts = path.split('/');
    final fileName = parts.last;
    final folder = parts.sublist(0, parts.length - 1).join('/');
    folders.putIfAbsent(folder, () => []);
    folders[folder]!.add(StoredAvatarEntry(name: fileName));
  }

  @override
  String getPublicUrl({
    required String bucket,
    required String path,
  }) {
    return 'https://example.supabase.co/storage/v1/object/public/$bucket/$path';
  }

  @override
  Future<String> getAccessibleUrl({
    required String bucket,
    required String path,
  }) async {
    return getPublicUrl(bucket: bucket, path: path);
  }

  @override
  Future<Uint8List?> downloadBytes({
    required String bucket,
    required String path,
  }) async {
    return storedBytes['$bucket/$path'];
  }

  @override
  Future<List<StoredAvatarEntry>> listFiles({
    required String bucket,
    required String folderPath,
    required int limit,
  }) async {
    return folders[folderPath] ?? const [];
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProfileImageService.clearMemoryCache();
  });

  group('ProfileImageService storage paths & history sorting', () {
    test('builds immutable role/userId/avatar_ms path', () {
      final studentPath = ProfileImageService.buildStoragePath(
        role: 'student',
        userId: 'STU-113',
        utcTimestampMs: 1797451200000,
        extension: 'webp',
      );
      expect(studentPath, 'student/STU-113/avatar_1797451200000.webp');

      final facultyPath = ProfileImageService.buildStoragePath(
        role: 'faculty',
        userId: 'FAC-504',
        utcTimestampMs: 1797451300000,
        extension: 'jpg',
      );
      expect(facultyPath, 'faculty/FAC-504/avatar_1797451300000.jpg');
    });

    test('filters placeholders, sorts newest first, and preserves previous images', () async {
      final storage = _FakeStorageClient();
      storage.folders['student/STU-113'] = const [
        StoredAvatarEntry(name: '.emptyFolderPlaceholder', isPlaceholder: true),
        StoredAvatarEntry(name: 'notes.txt'),
        StoredAvatarEntry(name: 'avatar_1700000000000.webp'),
        StoredAvatarEntry(name: 'avatar_1797451200000.webp'),
        StoredAvatarEntry(name: 'avatar_1750000000000.jpg'),
      ];

      final service = ProfileImageService(storage: storage);
      final history = await service.fetchProfileImageHistory(
        role: 'student',
        userId: 'STU-113',
      );

      expect(history.length, 3);
      expect(history.first.fileName, 'avatar_1797451200000.webp');
      expect(
        history.skip(1).map((e) => e.fileName).toList(),
        ['avatar_1750000000000.jpg', 'avatar_1700000000000.webp'],
      );
    });
  });

  group('ProfileImageService compression helper', () {
    test('falls back to JPEG when WebP fails and re-compresses if > 500 KB', () async {
      final service = ProfileImageService(storage: _FakeStorageClient());
      final picked = XFile.fromData(
        Uint8List(1024),
        name: 'avatar.png',
        path: 'avatar.png',
      );

      final calls = <String>[];
      final result = await service.compressImage(
        picked,
        compressOverride: (path, format, quality) async {
          calls.add('${format.name}:$quality');
          if (format == CompressFormat.webp) return null; // force JPEG fallback
          if (quality == 75) return Uint8List(600 * 1024); // > 500 KB
          return Uint8List(180 * 1024); // <= 500 KB at quality 55
        },
      );

      expect(calls, ['webp:75', 'jpeg:75', 'jpeg:55']);
      expect(result.extension, 'jpg');
      expect(result.contentType, 'image/jpeg');
      expect(result.bytes.lengthInBytes, 180 * 1024);
    });

    test('rejects image > 2 MB after compression', () async {
      final service = ProfileImageService(storage: _FakeStorageClient());
      final picked = XFile.fromData(
        Uint8List(1024),
        name: 'huge.png',
        path: 'huge.png',
      );

      expect(
        () => service.compressImage(
          picked,
          compressOverride: (_, __, ___) async =>
              Uint8List((2 * 1024 * 1024) + 10),
        ),
        throwsA(isA<ProfileImageException>()),
      );
    });
  });

  group('ProfileImageService upload & local URL cache', () {
    test('uploads with upsert=false & cacheControl=31536000 and updates cache', () async {
      final storage = _FakeStorageClient();
      final service = ProfileImageService(storage: storage);
      final picked = XFile.fromData(
        Uint8List(64 * 1024),
        name: 'me.webp',
        path: 'me.webp',
      );

      final url = await service.uploadProfileImage(
        role: 'faculty',
        userId: 'FAC-504',
        pickedFile: picked,
      );

      expect(storage.uploads.length, 1);
      final upload = storage.uploads.first;
      expect(upload['bucket'], 'avatars');
      expect(upload['upsert'], isFalse);
      expect(upload['cacheControl'], '31536000');
      expect((upload['path'] as String).startsWith('faculty/FAC-504/avatar_'), isTrue);

      final cached = await service.getCachedProfileImageUrl(
        role: 'faculty',
        userId: 'FAC-504',
      );
      expect(cached, url);
    });

    test('loadImageBytes falls back to Supabase downloadBytes when HTTP fails without sqflite', () async {
      final storage = _FakeStorageClient();
      const path = 'student/STU-113/avatar_1797451200001.webp';
      final expectedBytes = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 1, 2, 3, 4]);
      storage.storedBytes['avatars/$path'] = expectedBytes;
      final service = ProfileImageService(storage: storage);

      final loaded = await service.loadImageBytes(
        url: 'https://example.supabase.co/storage/v1/object/public/avatars/$path',
        storagePath: path,
        httpGetOverride: (_) async => http.Response('{"error":"Unauthorized"}', 403),
      );

      expect(loaded, equals(expectedBytes));
    });
  });

  group('ProfileAvatarWidget fallback & cached rendering', () {
    testWidgets('shows initials fallback when user has no uploaded images', (tester) async {
      final storage = _FakeStorageClient();
      final service = ProfileImageService(storage: storage);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileAvatarWidget(
              role: 'student',
              userId: 'STU-999',
              fallbackName: 'Vaibhav Jawadwar',
              service: service,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('VJ'), findsOneWidget);
      expect(find.byType(CachedSupabaseAvatarImage), findsNothing);
    });

    testWidgets('renders CachedSupabaseAvatarImage when URL is cached', (tester) async {
      final storage = _FakeStorageClient();
      storage.folders['student/STU-113'] = const [
        StoredAvatarEntry(name: 'avatar_1797451200000.webp'),
      ];
      final service = ProfileImageService(storage: storage);
      await service.getLatestProfileImageUrl(
        role: 'student',
        userId: 'STU-113',
        forceRefresh: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProfileAvatarWidget(
              role: 'student',
              userId: 'STU-113',
              fallbackName: 'Vaibhav Jawadwar',
              service: service,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(CachedSupabaseAvatarImage), findsOneWidget);
    });
  });
}
