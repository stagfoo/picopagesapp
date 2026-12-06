import '../models/app_entry.dart';

/// Filters the shelf for the home screen's search: case-insensitive
/// substring match on the title (every word in [query] must appear), with
/// favourites first and then alphabetical, so the result reads like a
/// catalogue rather than the free-form grid.
List<AppEntry> searchApps(
  Iterable<AppEntry> apps,
  String query, {
  bool favouritesOnly = false,
}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final matches = apps.where((app) {
    if (favouritesOnly && !app.favourite) return false;
    final title = app.title.toLowerCase();
    return words.every(title.contains);
  }).toList();
  matches.sort((a, b) {
    if (a.favourite != b.favourite) return a.favourite ? -1 : 1;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return matches;
}
