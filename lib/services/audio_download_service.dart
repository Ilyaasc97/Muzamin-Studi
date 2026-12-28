import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:path/path.dart' as p;

import 'audio_cache_service.dart';

/// خدمة مسؤولة عن تحميل الملفات الصوتية البعيدة إلى ذاكرة التخزين المؤقت عبر HTTP
class AudioDownloadService {
  HttpClient? _activeClient;
  IOSink? _activeSink;
  File? _activeFile;
  bool _cancelRequested = false;

  bool get isCancelled => _cancelRequested;

  void resetCancellation() {
    _cancelRequested = false;
  }

  /// إلغاء التحميل النشط وتنظيف الموارد والملف المؤقت
  void cancel() {
    _cancelRequested = true;
    try {
      _activeClient?.close(force: true);
    } catch (_) {}
    _activeClient = null;

    try {
      _activeSink?.close();
    } catch (_) {}
    _activeSink = null;

    if (_activeFile != null && _activeFile!.existsSync()) {
      try {
        _activeFile!.deleteSync();
      } catch (_) {}
    }
    _activeFile = null;
  }

  /// تحميل ملف صوتي من [uri] إلى مجلد التخزين المؤقت وإرجاع الملف الناتج
  Future<File> downloadToCache({
    required Uri uri,
    required String name,
    void Function(double progress)? onProgress,
  }) async {
    File? tempFile;
    try {
      final Directory dir = await AudioCacheService.instance.getCacheDirectory();
      final String cacheDir = dir.path;

      final String ext = p.extension(name).isNotEmpty ? p.extension(name) : '.mp3';
      final String sanitized = name.replaceAll(RegExp(r'[^a-zA-Z0-9_\.\-]'), '_');
      final String safeName = sanitized.isEmpty ? 'audio$ext' : sanitized;
      final String targetPath = p.join(
        cacheDir,
        '${DateTime.now().millisecondsSinceEpoch}_$safeName',
      );
      tempFile = File(targetPath);
      _activeFile = tempFile;

      final HttpClient client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      _activeClient = client;

      final HttpClientRequest request = await client.getUrl(uri);
      request.followRedirects = true;
      request.maxRedirects = 5;

      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          throw TimeoutException('errors.timeout'.tr());
        },
      );

      if (_cancelRequested) {
        throw Exception('Download cancelled by user');
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}: ${response.reasonPhrase}');
      }

      final int totalBytes = response.contentLength;
      int receivedBytes = 0;
      final IOSink sink = tempFile.openWrite();
      _activeSink = sink;

      await for (final List<int> chunk in response) {
        if (_cancelRequested) {
          throw Exception('Download cancelled by user');
        }
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          onProgress?.call(receivedBytes / totalBytes);
        }
      }

      await sink.flush();
      await sink.close();
      _activeSink = null;

      if (_cancelRequested) {
        throw Exception('Download cancelled by user');
      }

      return tempFile;
    } catch (_) {
      if (tempFile != null && tempFile.existsSync()) {
        try {
          tempFile.deleteSync();
        } catch (_) {}
      }
      rethrow;
    } finally {
      _activeClient?.close(force: true);
      _activeClient = null;
      _activeSink = null;
      _activeFile = null;
    }
  }
}
