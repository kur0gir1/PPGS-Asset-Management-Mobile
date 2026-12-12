import 'package:http/http.dart' as http;

bool isNativeAndroidPlatform() => false;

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
  throw UnsupportedError('APK installation is not supported on web.');
}
