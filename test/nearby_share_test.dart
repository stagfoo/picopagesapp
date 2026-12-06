import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/nearby_share.dart';
import 'package:picopages/services/page_bundle.dart';

void main() {
  group('pickLanAddress', () {
    test('prefers Wi-Fi private addresses', () {
      expect(
        pickLanAddress([
          ('rmnet_data0', '10.12.0.5'),
          ('lo', '127.0.0.1'),
          ('wlan0', '192.168.1.23'),
        ]),
        '192.168.1.23',
      );
    });

    test('ignores public, loopback and junk addresses', () {
      expect(pickLanAddress([('wlan0', '8.8.8.8'), ('lo', '127.0.0.1'), ('x', 'nope')]), isNull);
      expect(pickLanAddress([('wlan0', '172.32.0.1')]), isNull);
      expect(pickLanAddress([('wlan0', '172.20.0.1')]), '172.20.0.1');
    });
  });

  group('NearbyShareServer', () {
    late Directory temp;
    late Directory folder;
    late NearbyShareServer server;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('nearby');
      folder = Directory('${temp.path}/app')..createSync();
      File('${folder.path}/index.html').writeAsStringSync('<p>hi</p>');
      File('${folder.path}/js/app.js')
        ..createSync(recursive: true)
        ..writeAsStringSync('1');
      File('${folder.path}/uploads/secret.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('private');
      final bundle = await buildPageBundle(folder: folder, title: 'Drum <b>', outDir: Directory('${temp.path}/out'));
      server = NearbyShareServer(folder: folder, title: 'Drum <b>', bundle: bundle, token: 'tok123');
      await server.start(address: InternetAddress.loopbackIPv4);
    });

    tearDown(() async {
      await server.stop();
      await temp.delete(recursive: true);
    });

    Future<(int, String)> get(String path) async {
      final client = HttpClient();
      final response = await (await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}$path'))).close();
      final body = await utf8.decodeStream(response);
      client.close();
      return (response.statusCode, body);
    }

    test('everything without the token is a 404', () async {
      expect((await get('/')).$1, 404);
      expect((await get('/page/index.html')).$1, 404);
      expect((await get('/wrong/')).$1, 404);
    });

    test('landing page escapes the title and links the download', () async {
      final (status, body) = await get('/tok123/');
      expect(status, 200);
      expect(body, contains('Drum &lt;b&gt;'));
      expect(body, contains('download/drum-b.zip'));
    });

    test('serves the bundle and counts downloads', () async {
      var downloads = 0;
      server.onDownload = () => downloads++;
      final client = HttpClient();
      final response =
          await (await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/tok123/download/drum-b.zip'))).close();
      final bytes = await response.fold<List<int>>([], (a, b) => a..addAll(b));
      client.close();
      expect(response.statusCode, 200);
      expect(bytes.length, server.bundle.lengthSync());
      expect(downloads, 1);
    });

    test('serves page files but never uploads or traversal', () async {
      expect(await get('/tok123/page/'), (200, '<p>hi</p>'));
      expect(await get('/tok123/page/js/app.js'), (200, '1'));
      expect((await get('/tok123/page/uploads/secret.txt')).$1, 404);
      expect((await get('/tok123/page/../../etc/passwd')).$1, 404);
      expect((await get('/tok123/page/%2e%2e/uploads/secret.txt')).$1, 404);
    });
  });
}
