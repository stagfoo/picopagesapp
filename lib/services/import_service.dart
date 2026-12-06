import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';

import 'package:path/path.dart' as p;

import '../models/app_entry.dart';
import 'app_repository.dart';

class ImportService {
  final AppRepository repository;

  ImportService(this.repository);

  /// Opens a file picker for a single .html file or a .zip bundle, imports
  /// it into its own app folder, and registers it. Returns null if the user
  /// cancelled the picker.
  Future<AppEntry?> importFromPicker() async {
    final picked = await _pickHtmlOrZip();
    if (picked == null) return null;

    final entry = await repository.registerApp(
      title: _titleFromFileName(picked.name),
    );
    final folder = repository.folderFor(entry);
    await folder.create(recursive: true);
    await _installInto(folder, picked);
    return entry;
  }

  /// Creates a new app straight from HTML text (e.g. pasted back from an AI
  /// chat). [html] should already be cleaned with [extractHtmlFromPaste].
  Future<AppEntry> importFromHtmlString(String html, {String? title}) async {
    final name = (title?.trim().isNotEmpty ?? false)
        ? title!.trim()
        : titleFromHtml(html) ?? 'New page';
    final entry = await repository.registerApp(title: name);
    final folder = repository.folderFor(entry);
    await folder.create(recursive: true);
    await File('${folder.path}/index.html').writeAsString(html);
    return entry;
  }

  /// Imports an .html/.htm/.zip file that arrived from outside the picker
  /// (shared to PicoPages, or opened with it). [fileName] decides how it's
  /// treated; throws [FormatException] for anything else.
  Future<AppEntry> importFromFile(File file, String fileName) async {
    final ext = fileName.split('.').last.toLowerCase();
    if (!const {'html', 'htm', 'zip'}.contains(ext)) {
      throw FormatException('Not an .html or .zip file: $fileName');
    }
    final entry = await repository.registerApp(title: _titleFromFileName(fileName));
    final folder = repository.folderFor(entry);
    await folder.create(recursive: true);
    await _installInto(folder, _PickedFile(file, fileName));
    return entry;
  }

  /// Replaces an existing app's served files (a new version of the same
  /// app) while leaving its identity intact: the Hive storage box is keyed
  /// by the app's id (untouched here), and the `uploads/` folder — the
  /// app's own sandbox-uploaded files — is preserved rather than wiped.
  /// Returns false if the user cancelled the picker.
  Future<bool> updateAppFiles(AppEntry entry) async {
    final picked = await _pickHtmlOrZip();
    if (picked == null) return false;

    final folder = repository.folderFor(entry);
    await _clearFolderExceptUploads(folder);
    await _installInto(folder, picked);
    return true;
  }

  Future<_PickedFile?> _pickHtmlOrZip() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['html', 'htm', 'zip'],
    );
    if (result == null || result.files.single.path == null) return null;
    final file = result.files.single;
    return _PickedFile(File(file.path!), file.name);
  }

  Future<void> _installInto(Directory folder, _PickedFile picked) async {
    final ext = picked.name.split('.').last.toLowerCase();
    if (ext == 'zip') {
      await _extractZip(picked.file, folder);
      await _flattenIfNested(folder);
    } else {
      await picked.file.copy('${folder.path}/index.html');
    }
  }

  /// Deletes everything in [folder] except the `uploads` subfolder, so
  /// updating an app's files doesn't destroy what it saved through the
  /// sandbox's upload endpoint.
  Future<void> _clearFolderExceptUploads(Directory folder) async {
    if (!await folder.exists()) {
      await folder.create(recursive: true);
      return;
    }
    await for (final entity in folder.list()) {
      final segments = entity.uri.pathSegments.where((s) => s.isNotEmpty);
      if (segments.isEmpty) continue;
      if (segments.last == 'uploads') continue;
      await entity.delete(recursive: true);
    }
  }

  Future<void> _extractZip(File zipFile, Directory destination) async {
    await extractZipBytes(await zipFile.readAsBytes(), destination);
  }

  /// If the zip contained a single top-level folder wrapping everything
  /// (e.g. `my-app/index.html`) instead of files at the root, hoist its
  /// contents up so the server's root always has index.html directly in it.
  /// Ignores an existing `uploads/` folder when deciding this, since an
  /// app update preserves that alongside whatever the new zip contains.
  Future<void> _flattenIfNested(Directory folder) async {
    final indexAtRoot = File('${folder.path}/index.html');
    if (await indexAtRoot.exists()) return;

    final entries = await folder.list().toList();
    final relevant = entries.where((e) {
      final segments = e.uri.pathSegments.where((s) => s.isNotEmpty);
      return segments.isNotEmpty && segments.last != 'uploads';
    }).toList();
    if (relevant.length == 1 && relevant.first is Directory) {
      final nested = relevant.first as Directory;
      final nestedIndex = File('${nested.path}/index.html');
      if (await nestedIndex.exists()) {
        for (final child in await nested.list().toList()) {
          final newPath = '${folder.path}/${child.uri.pathSegments.last}';
          await child.rename(newPath);
        }
        await nested.delete(recursive: true);
      }
    }
  }

  String _titleFromFileName(String fileName) {
    final base = fileName.contains('.')
        ? fileName.substring(0, fileName.lastIndexOf('.'))
        : fileName;
    return base
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}

class _PickedFile {
  final File file;
  final String name;
  _PickedFile(this.file, this.name);
}

/// Pulls the HTML document out of text pasted from an AI chat: the contents
/// of a ```html fenced block if there is one (preferring a block that holds
/// a whole document), otherwise the text itself. Returns null if what's left
/// doesn't look like HTML at all.
String? extractHtmlFromPaste(String text) {
  final fences = RegExp(r'```[a-zA-Z]*[ \t]*\r?\n([\s\S]*?)```').allMatches(text);
  final blocks = fences.map((m) => m.group(1)!.trim()).toList();
  bool isDocument(String s) => RegExp(r'<!doctype html|<html', caseSensitive: false).hasMatch(s);
  String candidate;
  if (blocks.isNotEmpty) {
    candidate = blocks.firstWhere(isDocument, orElse: () => blocks.first);
  } else {
    candidate = text.trim();
  }
  if (!RegExp(r'<[a-zA-Z!]').hasMatch(candidate)) return null;
  return candidate;
}

/// The page's own `<title>`, if it has a non-empty one.
String? titleFromHtml(String html) {
  final match = RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false).firstMatch(html);
  final title = match?.group(1)?.replaceAll(RegExp(r'\s+'), ' ').trim();
  return (title == null || title.isEmpty) ? null : title;
}

/// Turns a zip entry name into a safe path relative to the page's folder, or
/// null if the entry must be skipped: absolute paths, drive letters and any
/// `..` that would climb out of the folder (a "zip-slip" archive could
/// otherwise overwrite files elsewhere in the app's storage).
String? safeZipEntryPath(String name) {
  final normalised = name.replaceAll('\\', '/');
  if (normalised.startsWith('/') ||
      RegExp(r'^[A-Za-z]:').hasMatch(normalised)) {
    return null;
  }
  final parts = <String>[];
  for (final segment in normalised.split('/')) {
    if (segment.isEmpty || segment == '.') continue;
    if (segment == '..') {
      if (parts.isEmpty) return null;
      parts.removeLast();
      continue;
    }
    if (segment.contains('\x00')) return null;
    parts.add(segment);
  }
  return parts.isEmpty ? null : parts.join('/');
}

/// Extracts a zip archive's [bytes] into [destination], refusing anything
/// that would end up outside it ("zip-slip"):
///
/// * entry names are normalised by [safeZipEntryPath] — absolute paths,
///   drive letters, NUL bytes and `..` that climbs out are skipped;
/// * symbolic-link entries are skipped entirely, so an archive can't plant a
///   link that a later entry (or a later import) writes through;
/// * each target's parent is resolved through any symlinks already on disk
///   and must still sit inside the destination's real path.
///
/// Unsafe entries are skipped rather than failing the whole import. Returns
/// the relative paths that were written.
Future<List<String>> extractZipBytes(
  List<int> bytes,
  Directory destination,
) async {
  final archive = ZipDecoder().decodeBytes(bytes);
  await destination.create(recursive: true);
  final root = await destination.resolveSymbolicLinks();
  final written = <String>[];
  for (final file in archive) {
    if (file.isSymbolicLink) continue;
    final relative = safeZipEntryPath(file.name);
    if (relative == null) continue;
    final outPath = p.join(root, relative);
    if (!p.isWithin(root, outPath)) continue;
    if (file.isFile) {
      final parent = Directory(p.dirname(outPath));
      await parent.create(recursive: true);
      final realParent = await parent.resolveSymbolicLinks();
      if (realParent != root && !p.isWithin(root, realParent)) continue;
      final target = p.join(realParent, p.basename(outPath));
      // Never write through a symlink that's already sitting at the target.
      if (await FileSystemEntity.isLink(target)) continue;
      await File(target).writeAsBytes(file.content as List<int>);
      written.add(relative);
    } else {
      final dir = Directory(outPath);
      await dir.create(recursive: true);
      final realDir = await dir.resolveSymbolicLinks();
      if (realDir != root && !p.isWithin(root, realDir)) {
        continue;
      }
    }
  }
  return written;
}
