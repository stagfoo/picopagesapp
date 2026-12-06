import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import 'page_bundle.dart';

/// "Share nearby": for one session, serves a page to a friend on the same
/// Wi-Fi. The QR code is a plain URL — `http://<lan-ip>:<port>/<token>/` —
/// so their ordinary camera app opens it in a browser. From there they can
/// try the page in the browser, or download it and open it with PicoPages.
///
/// Same-LAN only, no relay, nothing on the internet. Every path needs the
/// random token; without it the server only ever answers 404. Only the
/// page's own files are served — never `uploads/` or `sets/` — and only by
/// exact name from a list made when the session starts, so there is no
/// path to walk out of the folder.
class NearbyShareServer {
  final Directory folder;
  final String title;
  final File bundle;
  final String token;

  /// Called whenever someone downloads the bundle, so the UI can say so.
  void Function()? onDownload;

  HttpServer? _server;
  Set<String> _pageFiles = const {};

  NearbyShareServer({
    required this.folder,
    required this.title,
    required this.bundle,
    String? token,
  }) : token = token ?? _newToken();

  static String _newToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(12, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  int get port => _server!.port;

  String get bundleName => p.basename(bundle.path);

  /// Starts listening on every interface (so LAN peers can reach it).
  /// [address] is for tests, which bind to loopback.
  Future<int> start({InternetAddress? address}) async {
    _pageFiles = (await pageFilesIn(folder)).toSet();
    _server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, 0);
    _server!.listen(_handle);
    return _server!.port;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  String urlFor(String host) => 'http://$host:$port/$token/';

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    response.headers.set('Cache-Control', 'no-store');
    response.headers.set('Referrer-Policy', 'no-referrer');
    try {
      final segments = request.uri.pathSegments;
      if (request.method != 'GET' || segments.isEmpty || segments.first != token) {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      final rest = segments.sublist(1).where((s) => s.isNotEmpty).toList();
      if (rest.isEmpty) {
        response.headers.contentType = ContentType.html;
        response.write(_landingPage());
        return;
      }
      if (rest.length == 2 && rest.first == 'download' && rest[1] == bundleName) {
        final isZip = bundleName.endsWith('.zip');
        response.headers.contentType =
            isZip ? ContentType('application', 'zip') : ContentType.html;
        response.headers.set('Content-Disposition', 'attachment; filename="$bundleName"');
        await response.addStream(bundle.openRead());
        onDownload?.call();
        return;
      }
      if (rest.first == 'page') {
        final relative = rest.sublist(1).join('/');
        final file = relative.isEmpty ? 'index.html' : relative;
        if (_pageFiles.contains(file)) {
          response.headers.contentType = _contentTypeFor(file);
          await response.addStream(File(p.join(folder.path, file)).openRead());
          return;
        }
      }
      response.statusCode = HttpStatus.notFound;
    } finally {
      await response.close();
    }
  }

  String _landingPage() {
    final safeTitle = const HtmlEscape().convert(title);
    final safeBundle = Uri.encodeComponent(bundleName);
    return '''<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>$safeTitle · PicoPages</title>
<style>
body{font-family:system-ui,sans-serif;background:#fde7f3;color:#3f3a52;margin:0;padding:24px;display:flex;justify-content:center}
main{background:#fff;border-radius:24px;padding:24px;max-width:420px;width:100%;box-shadow:0 6px 18px #b43c8c26}
h1{margin:0 0 4px;font-size:22px} p{color:#8a879b;line-height:1.4}
a.btn{display:block;text-align:center;padding:12px;border-radius:999px;margin-top:12px;text-decoration:none;font-weight:700}
.primary{background:#8e6fe0;color:#fff} .secondary{border:2px solid #8e6fe0;color:#8e6fe0}
</style></head>
<body><main>
<h1>$safeTitle</h1>
<p>Shared from a phone nearby with PicoPages. Nothing here touches the internet.</p>
<a class="btn primary" href="download/$safeBundle">Download $safeBundle</a>
<a class="btn secondary" href="page/">Try it in this browser</a>
<p>Have PicoPages? Open the download with it to put the page on your shelf.</p>
</main></body></html>''';
  }

  ContentType _contentTypeFor(String path) {
    switch (p.extension(path).toLowerCase()) {
      case '.html':
      case '.htm':
        return ContentType.html;
      case '.js':
      case '.mjs':
        return ContentType('application', 'javascript', charset: 'utf-8');
      case '.css':
        return ContentType('text', 'css', charset: 'utf-8');
      case '.json':
        return ContentType.json;
      case '.png':
        return ContentType('image', 'png');
      case '.jpg':
      case '.jpeg':
        return ContentType('image', 'jpeg');
      case '.gif':
        return ContentType('image', 'gif');
      case '.svg':
        return ContentType('image', 'svg+xml');
      case '.webp':
        return ContentType('image', 'webp');
      case '.mp3':
        return ContentType('audio', 'mpeg');
      case '.wav':
        return ContentType('audio', 'wav');
      case '.ogg':
        return ContentType('audio', 'ogg');
      case '.woff2':
        return ContentType('font', 'woff2');
      default:
        return ContentType.binary;
    }
  }
}

/// Picks the address a friend on the same Wi-Fi can reach: a private
/// (RFC 1918) IPv4 address, preferring Wi-Fi-looking interfaces over
/// mobile data, VPN or hotspot ones. Null if there is none (no Wi-Fi).
String? pickLanAddress(List<(String interfaceName, String address)> candidates) {
  bool isPrivate(String ip) {
    final parts = ip.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((x) => x == null)) return false;
    final a = parts[0]!, b = parts[1]!;
    return a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168);
  }

  int rank(String name) {
    final n = name.toLowerCase();
    if (n.startsWith('wlan') || n.startsWith('wifi') || n.startsWith('en')) return 0;
    if (n.startsWith('ap') || n.startsWith('swlan')) return 1; // hotspot
    if (n.startsWith('eth')) return 1;
    if (n.startsWith('rmnet') || n.startsWith('ccmni') || n.startsWith('tun') || n.startsWith('wg')) {
      return 3;
    }
    return 2;
  }

  final usable = candidates.where((c) => isPrivate(c.$2)).toList()
    ..sort((x, y) => rank(x.$1).compareTo(rank(y.$1)));
  return usable.isEmpty ? null : usable.first.$2;
}

/// The device's LAN address, or null when it isn't on a local network.
Future<String?> findLanAddress() async {
  final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
  return pickLanAddress([
    for (final i in interfaces)
      for (final a in i.addresses) (i.name, a.address),
  ]);
}
