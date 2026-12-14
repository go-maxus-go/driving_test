import 'package:web/web.dart' as web;

const String kLatestApkDownloadUrl =
    'https://github.com/go-maxus-go/driving_test/releases/latest/download/driving-exam.apk';

void openExternalUrl(String url) {
  final opened = web.window.open(url, '_blank', 'noopener,noreferrer');
  if (opened == null) {
    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..target = '_blank'
      ..rel = 'noopener noreferrer';
    anchor.click();
  }
}
