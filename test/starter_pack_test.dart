import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/starter_pack.dart';

void main() {
  test('the shipped manifest parses', () {
    final json = File('assets/starter_pack/manifest.json').readAsStringSync();
    final pages = parseStarterManifest(json);
    for (final page in pages) {
      expect(File('assets/starter_pack/${page.file}').existsSync(), isTrue,
          reason: '${page.file} is listed but missing');
    }
  });

  test('valid entries are kept, broken or unsafe ones skipped', () {
    final pages = parseStarterManifest('''{"pages": [
      {"id": "taiko", "title": "Taiko Drum", "file": "taiko.html", "emoji": "🥁"},
      {"id": "cards", "title": "Flashcards", "file": "cards.zip"},
      {"id": "taiko", "title": "Duplicate id", "file": "x.html"},
      {"id": "bad", "title": "Not a page", "file": "x.png"},
      {"id": "escape", "title": "Escape", "file": "../secret.html"},
      {"title": "No id", "file": "y.html"}
    ]}''');
    expect(pages.map((p) => p.id), ['taiko', 'cards']);
    expect(pages.first.emoji, '🥁');
  });

  test('garbage manifests give an empty pack', () {
    expect(parseStarterManifest('[]'), isEmpty);
    expect(parseStarterManifest('{"pages": "nope"}'), isEmpty);
  });
}
