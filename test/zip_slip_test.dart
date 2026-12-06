import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/import_service.dart';

List<int> _zip(
  Map<String, String> files, {
  Map<String, String> links = const {},
}) {
  final archive = Archive();
  files.forEach((name, body) {
    final data = utf8.encode(body);
    archive.addFile(ArchiveFile(name, data.length, data));
  });
  links.forEach((name, target) {
    final data = utf8.encode(target);
    // Unix symlink mode, so the decoder flags it as a link.
    archive.addFile(ArchiveFile(name, data.length, data)..mode = 0xA1FF);
  });
  final bytes = ZipEncoder().encode(archive)!;
  // The encoder always writes "made by MS-DOS"; mark each central directory
  // record as made by Unix (3) so the mode bits above are honoured.
  for (var i = 0; i + 5 < bytes.length; i++) {
    if (bytes[i] == 0x50 &&
        bytes[i + 1] == 0x4b &&
        bytes[i + 2] == 0x01 &&
        bytes[i + 3] == 0x02) {
      bytes[i + 5] = 3;
    }
  }
  return bytes;
}

void main() {
  group('safeZipEntryPath', () {
    test('keeps normal entries', () {
      expect(safeZipEntryPath('index.html'), 'index.html');
      expect(safeZipEntryPath('my-app/js/app.js'), 'my-app/js/app.js');
      expect(safeZipEntryPath('./a/./b.png'), 'a/b.png');
      expect(safeZipEntryPath('a/b/../c.css'), 'a/c.css');
    });

    test('rejects entries that escape the folder', () {
      expect(safeZipEntryPath('../evil.html'), isNull);
      expect(safeZipEntryPath('a/../../evil.html'), isNull);
      expect(safeZipEntryPath('..\\..\\evil.html'), isNull);
      expect(safeZipEntryPath('/etc/passwd'), isNull);
      expect(safeZipEntryPath('\\\\server\\share\\evil'), isNull);
      expect(safeZipEntryPath('C:/Windows/evil.dll'), isNull);
      expect(safeZipEntryPath('a/evil\x00.html'), isNull);
    });

    test('rejects empty names', () {
      expect(safeZipEntryPath(''), isNull);
      expect(safeZipEntryPath('./'), isNull);
    });
  });

  group('extractZipBytes', () {
    late Directory sandbox;
    late Directory dest;

    setUp(() async {
      sandbox = await Directory.systemTemp.createTemp('zipslip');
      dest = Directory('${sandbox.path}/app');
    });

    tearDown(() async => sandbox.delete(recursive: true));

    test('writes normal entries inside the folder', () async {
      final written = await extractZipBytes(
        _zip({'index.html': '<p>hi</p>', 'js/app.js': '1'}),
        dest,
      );
      expect(written, containsAll(['index.html', 'js/app.js']));
      expect(File('${dest.path}/js/app.js').readAsStringSync(), '1');
    });

    test('never writes outside the folder for a crafted zip', () async {
      await extractZipBytes(
        _zip({
          'index.html': 'ok',
          '../escaped.html': 'pwned',
          'a/../../escaped2.html': 'pwned',
          '..\\escaped3.html': 'pwned',
          '${sandbox.path}/abs.html': 'pwned',
        }),
        dest,
      );
      final outside = sandbox
          .listSync()
          .map((e) => e.uri.pathSegments.where((s) => s.isNotEmpty).last)
          .toList();
      expect(outside, ['app']);
      expect(File('${dest.path}/index.html').existsSync(), isTrue);
    });

    test('skips symlink entries', () async {
      await extractZipBytes(
        _zip({'index.html': 'ok'}, links: {'link': '..'}),
        dest,
      );
      expect(
        ZipDecoder()
            .decodeBytes(_zip({}, links: {'link': '..'}))
            .first
            .isSymbolicLink,
        isTrue,
      );
      expect(FileSystemEntity.isLinkSync('${dest.path}/link'), isFalse);
      expect(File('${dest.path}/link').existsSync(), isFalse);
    });

    test('does not write through a symlink already on disk', () async {
      final outsideDir = Directory('${sandbox.path}/outside')..createSync();
      dest.createSync();
      Link('${dest.path}/uploads').createSync(outsideDir.path);
      Link('${dest.path}/top.html').createSync('${outsideDir.path}/top.html');

      await extractZipBytes(
        _zip({'uploads/evil.html': 'pwned', 'top.html': 'pwned'}),
        dest,
      );
      expect(outsideDir.listSync(), isEmpty);
    });
  });
}
