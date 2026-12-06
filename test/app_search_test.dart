import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/models/app_entry.dart';
import 'package:picopages/services/app_search.dart';

AppEntry _app(String title, {bool favourite = false}) => AppEntry(
      id: title,
      title: title,
      folderName: title,
      importedAt: DateTime(2026),
      order: 0,
      favourite: favourite,
    );

void main() {
  final apps = [
    _app('Taiko Drum'),
    _app('Japanese Flashcards', favourite: true),
    _app('recipe tracker'),
    _app('Drum Machine', favourite: true),
  ];

  List<String> titles(List<AppEntry> list) => list.map((a) => a.title).toList();

  test('empty query lists everything, favourites first then A-Z', () {
    expect(titles(searchApps(apps, '')),
        ['Drum Machine', 'Japanese Flashcards', 'recipe tracker', 'Taiko Drum']);
  });

  test('matches case-insensitively, every word must appear', () {
    expect(titles(searchApps(apps, 'DRUM')), ['Drum Machine', 'Taiko Drum']);
    expect(titles(searchApps(apps, 'drum taiko')), ['Taiko Drum']);
    expect(searchApps(apps, 'nothing'), isEmpty);
  });

  test('favourites-only filter', () {
    expect(titles(searchApps(apps, '', favouritesOnly: true)), ['Drum Machine', 'Japanese Flashcards']);
    expect(titles(searchApps(apps, 'drum', favouritesOnly: true)), ['Drum Machine']);
  });

  test('favourite survives a save/load round trip', () {
    final restored = AppEntry.fromMap(_app('x', favourite: true).toMap());
    expect(restored.favourite, isTrue);
  });
}
