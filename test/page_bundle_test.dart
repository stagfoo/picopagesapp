import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/import_service.dart';
import 'package:picopages/services/page_bundle.dart';

void main() {
  late Directory temp;
  late Directory folder;
  late Directory out;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('bundle');
    folder = Directory('${temp.path}/app')..createSync();
    out = Directory('${temp.path}/out');
  });

  tearDown(() => temp.delete(recursive: true));

  void write(String relative, String body) {
    File('${folder.path}/$relative')
      ..createSync(recursive: true)
      ..writeAsStringSync(body);
  }

  test('a single-file page is shared as .html', () async {
    write('index.html', '<p>hi</p>');
    write('uploads/photo.png', 'private');
    final file = await buildPageBundle(folder: folder, title: 'Taiko Drum!', outDir: out);
    expect(file.path, endsWith('/taiko-drum.html'));
    expect(file.readAsStringSync(), '<p>hi</p>');
  });

  test('a multi-file page is shared as a zip without uploads or sets', () async {
    write('index.html', '<p>hi</p>');
    write('js/app.js', '1');
    write('uploads/photo.png', 'private');
    write('sets/bg/one.png', 'private');
    final file = await buildPageBundle(folder: folder, title: 'Flash', outDir: out);
    expect(file.path, endsWith('/flash.zip'));
    final names = ZipDecoder().decodeBytes(file.readAsBytesSync()).map((f) => f.name).toList();
    expect(names, ['index.html', 'js/app.js']);
  });

  test('a shared zip round-trips through the importer', () async {
    write('index.html', '<p>hi</p>');
    write('css/a.css', 'body{}');
    final file = await buildPageBundle(folder: folder, title: 'Round', outDir: out);
    final dest = Directory('${temp.path}/imported');
    final written = await extractZipBytes(file.readAsBytesSync(), dest);
    expect(written, unorderedEquals(['index.html', 'css/a.css']));
  });

  test('an empty folder cannot be shared', () async {
    expect(() => buildPageBundle(folder: folder, title: 'x', outDir: out), throwsStateError);
  });
}
