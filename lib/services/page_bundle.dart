import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'storage_root.dart';

/// Top-level folders inside an app's folder that hold the user's own data
/// (sandbox uploads, imported image sets), not the page itself. They stay
/// on this phone when a page is shared.
const _privateFolders = {'uploads', 'sets'};

/// The files that make up the page in [folder], as paths relative to it,
/// leaving out the user's own data folders. Sorted, so bundles are stable.
Future<List<String>> pageFilesIn(Directory folder) async {
  final files = <String>[];
  await for (final entity in folder.list(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final relative = p.relative(entity.path, from: folder.path).replaceAll(r'\', '/');
    if (_privateFolders.contains(relative.split('/').first)) continue;
    files.add(relative);
  }
  files.sort();
  return files;
}

/// Packages the page in [folder] for sending to someone else, in the same
/// shape the importer accepts: a lone `index.html` goes out as
/// `<title>.html`, anything with more files as `<title>.zip`. Written into
/// [outDir]; returns the file.
Future<File> buildPageBundle({
  required Directory folder,
  required String title,
  required Directory outDir,
}) async {
  final files = await pageFilesIn(folder);
  if (files.isEmpty) {
    throw StateError('"$title" has no files to share');
  }
  await outDir.create(recursive: true);
  final base = slugify(title);

  if (files.length == 1 && files.single == 'index.html') {
    return File(p.join(folder.path, 'index.html')).copy(p.join(outDir.path, '$base.html'));
  }

  final archive = Archive();
  for (final relative in files) {
    final bytes = await File(p.join(folder.path, relative)).readAsBytes();
    archive.addFile(ArchiveFile(relative, bytes.length, bytes));
  }
  final zipBytes = ZipEncoder().encode(archive);
  if (zipBytes == null) throw StateError('failed to encode zip');
  final out = File(p.join(outDir.path, '$base.zip'));
  await out.writeAsBytes(zipBytes);
  return out;
}
