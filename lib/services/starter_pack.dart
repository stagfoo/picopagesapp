import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_repository.dart';
import 'app_settings.dart';
import 'import_service.dart';

/// One page in the bundled starter pack (assets/starter_pack/manifest.json).
class StarterPage {
  final String id;
  final String title;
  final String file;
  final String? emoji;

  const StarterPage({required this.id, required this.title, required this.file, this.emoji});
}

/// Parses the manifest. Entries missing an id, title or a .html/.zip file
/// are skipped rather than breaking the whole pack.
List<StarterPage> parseStarterManifest(String json) {
  final decoded = jsonDecode(json);
  final pages = decoded is Map ? decoded['pages'] : null;
  if (pages is! List) return const [];
  final result = <StarterPage>[];
  final seen = <String>{};
  for (final raw in pages) {
    if (raw is! Map) continue;
    final id = raw['id'];
    final title = raw['title'];
    final file = raw['file'];
    if (id is! String || title is! String || file is! String) continue;
    if (id.isEmpty || title.isEmpty || !seen.add(id)) continue;
    final ext = file.split('.').last.toLowerCase();
    if (!const {'html', 'htm', 'zip'}.contains(ext) || file.contains('/') || file.contains('..')) {
      continue;
    }
    result.add(StarterPage(id: id, title: title, file: file, emoji: raw['emoji'] as String?));
  }
  return result;
}

/// Installs the pages that ship inside the APK, so the shelf isn't empty on
/// day one. The list itself lives in assets/starter_pack/manifest.json;
/// adding a page is: drop the .html/.zip next to it and add an entry.
class StarterPackService {
  static const _dir = 'assets/starter_pack';

  final AppRepository repository;
  final AppSettings settings;
  final AssetBundle bundle;

  StarterPackService({required this.repository, required this.settings, AssetBundle? bundle})
      : bundle = bundle ?? rootBundle;

  Future<List<StarterPage>> pages() async {
    try {
      return parseStarterManifest(await bundle.loadString('$_dir/manifest.json'));
    } catch (_) {
      return const [];
    }
  }

  /// Pages in the pack this user doesn't have yet.
  Future<List<StarterPage>> pending() async {
    final installed = settings.installedStarterIds;
    return [for (final page in await pages()) if (!installed.contains(page.id)) page];
  }

  /// Installs every pending page; returns how many were added.
  Future<int> install() async {
    final todo = await pending();
    if (todo.isEmpty) return 0;
    final importer = ImportService(repository);
    final temp = Directory(p.join((await getTemporaryDirectory()).path, 'starter_pack'));
    await temp.create(recursive: true);
    final done = <String>[];
    for (final page in todo) {
      final data = await bundle.load('$_dir/${page.file}');
      final ext = page.file.split('.').last;
      final file = File(p.join(temp.path, '${page.id}.$ext'));
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      final entry = await importer.importFromFile(file, '${page.title}.$ext');
      entry.title = page.title;
      entry.iconEmoji = page.emoji;
      await repository.updateApp(entry);
      await file.delete();
      done.add(page.id);
    }
    await settings.addInstalledStarterIds(done);
    return done.length;
  }
}
