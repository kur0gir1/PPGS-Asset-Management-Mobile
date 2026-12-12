import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

bool isNativeAndroidPlatform() => !kIsWeb && Platform.isAndroid;

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

Future<void> _defaultOpenApkFile(String apkPath) async {
  final result = await OpenFilex.open(
    apkPath,
    type: 'application/vnd.android.package-archive',
  );
  if (result.type != ResultType.done) {
    throw StateError(result.message);
  }
}

Future<void> downloadVerifyAndInstallApk({
  required http.Client httpClient,
  required String apkDownloadUrl,
  required String filename,
  int? expectedSizeBytes,
  String? sha256Url,
  required String? Function(String checksumsText, String filename)
      parseExpectedSha256,
  required void Function(double progress) onProgress,
  Future<void> Function(String apkPath)? openApkFile,
  Future<dynamic> Function()? getTempDirectory,
}) async {
  File? downloadedFile;
  IOSink? sink;
  try {
    final request = http.Request('GET', Uri.parse(apkDownloadUrl));
    final streamed =
        await httpClient.send(request).timeout(const Duration(minutes: 2));
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw StateError('Failed to download APK (${streamed.statusCode}).');
    }

    final totalBytes = streamed.contentLength ?? expectedSizeBytes ?? 0;
    final dynamic rawDir = await (getTempDirectory ?? getTemporaryDirectory)();
    final tempDirPath = rawDir is Directory ? rawDir.path : rawDir.toString();
    final file = File(p.join(tempDirPath, filename));
    downloadedFile = file;
    sink = file.openWrite();

    final digestSink = _DigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    var received = 0;

    await for (final chunk in streamed.stream) {
      sink.add(chunk);
      hashInput.add(chunk);
      received += chunk.length;
      if (totalBytes > 0) {
        onProgress((received / totalBytes).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    sink = null;
    hashInput.close();

    if (sha256Url != null) {
      final shaResponse = await httpClient
          .get(Uri.parse(sha256Url))
          .timeout(const Duration(seconds: 15));
      if (shaResponse.statusCode >= 200 && shaResponse.statusCode < 300) {
        final expected = parseExpectedSha256(shaResponse.body, filename);
        if (expected != null) {
          final actual = (digestSink.value?.toString() ?? '').toLowerCase();
          if (actual != expected) {
            if (await file.exists()) {
              await file.delete();
            }
            throw StateError(
              'Downloaded APK failed SHA-256 integrity verification.',
            );
          }
        }
      }
    }

    onProgress(1.0);
    await (openApkFile ?? _defaultOpenApkFile)(file.path);
  } catch (_) {
    if (sink != null) {
      try {
        await sink.close();
      } catch (_) {}
    }
    if (downloadedFile != null && await downloadedFile.exists()) {
      try {
        await downloadedFile.delete();
      } catch (_) {}
    }
    rethrow;
  }
}
