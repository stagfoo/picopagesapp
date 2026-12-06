import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:picopages/models/app_entry.dart';
import 'package:picopages/services/local_server.dart';
import 'package:picopages/services/network_policy.dart';

void main() {
  group('normaliseAllowedOrigin', () {
    test('accepts hosts and URLs, reduces them to an origin', () {
      expect(normaliseAllowedOrigin('api.example.com'), 'https://api.example.com');
      expect(normaliseAllowedOrigin(' HTTPS://Example.com/some/path?q=1 '), 'https://example.com');
      expect(normaliseAllowedOrigin('http://192.168.1.5:8080'), 'http://192.168.1.5:8080');
      expect(normaliseAllowedOrigin('https://example.com:443'), 'https://example.com');
      expect(normaliseAllowedOrigin('*.example.com'), 'https://*.example.com');
    });

    test('rejects anything that is not a plain http(s) origin', () {
      expect(normaliseAllowedOrigin(''), isNull);
      expect(normaliseAllowedOrigin('ftp://example.com'), isNull);
      expect(normaliseAllowedOrigin('javascript:alert(1)'), isNull);
      expect(normaliseAllowedOrigin('*'), isNull);
      expect(normaliseAllowedOrigin('*.com'), isNull);
      expect(normaliseAllowedOrigin("example.com; script-src *"), isNull);
      expect(normaliseAllowedOrigin("example.com 'unsafe-inline'"), isNull);
      expect(normaliseAllowedOrigin('https://user:pw@example.com'), isNull);
    });
  });

  group('buildContentSecurityPolicy', () {
    test('network on sends no policy', () {
      expect(buildContentSecurityPolicy(networkAccess: true), isNull);
    });

    test('network off locks everything to self', () {
      final csp = buildContentSecurityPolicy(networkAccess: false)!;
      expect(csp, contains("default-src 'self' 'unsafe-inline' 'unsafe-eval' data: blob:;"));
      expect(csp, contains("connect-src 'self' data: blob:;"));
      expect(csp, contains("frame-src 'self' data: blob:;"));
      expect(csp, isNot(contains('https:')));
      expect(csp, isNot(contains('*')));
    });

    test('allowlisted origins are added, junk is dropped', () {
      final csp = buildContentSecurityPolicy(
        networkAccess: false,
        allowedOrigins: ['https://api.example.com', "evil.com; script-src *", 'https://api.example.com'],
      )!;
      expect(csp, contains("connect-src 'self' data: blob: https://api.example.com;"));
      expect('https://api.example.com'.allMatches(csp).length, 4);
      expect(csp, isNot(contains('evil')));
    });

    test('new apps default to network off', () {
      final entry = AppEntry(id: 'a', title: 'A', folderName: 'a', importedAt: DateTime(2026), order: 0);
      expect(entry.networkAccess, isFalse);
      final restored = AppEntry.fromMap({...entry.toMap()}..remove('networkAccess'));
      expect(restored.networkAccess, defaultNetworkAccess);
      expect(restored.allowedOrigins, isEmpty);
    });
  });

  group('LocalAppServer CSP header', () {
    late Directory tempDir;
    late LocalAppServer server;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('picopages_csp_');
      Hive.init(tempDir.path);
      final appDir = Directory('${tempDir.path}/app')..createSync();
      File('${appDir.path}/index.html').writeAsStringSync('<html><head></head><body>hi</body></html>');
      server = LocalAppServer(
        appId: 'csp-app',
        rootDir: appDir,
        contentSecurityPolicy: buildContentSecurityPolicy(networkAccess: false),
      );
      await server.start();
    });

    tearDown(() async {
      await server.stop();
      await Hive.close();
      await tempDir.delete(recursive: true);
    });

    Future<String?> cspOf(String path) async {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}$path'));
      final response = await request.close();
      await response.drain<void>();
      client.close();
      return response.headers.value('content-security-policy');
    }

    test('is sent while network is off and dropped once it is on', () async {
      expect(await cspOf('/index.html'), contains("connect-src 'self'"));
      server.contentSecurityPolicy = buildContentSecurityPolicy(networkAccess: true);
      expect(await cspOf('/index.html'), isNull);
    });
  });
}
