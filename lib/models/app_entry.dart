import '../services/network_policy.dart';

class AppEntry {
  final String id;
  String title;
  String? iconEmoji;
  String? iconImagePath;
  final String folderName;
  final DateTime importedAt;
  int order;
  int colSpan;
  int rowSpan;
  /// Grid position. -1 means "not yet placed" — the repository assigns a
  /// real position (first-fit) the first time it loads an item like this,
  /// which only happens once per item (on migration from the old
  /// order-based flow layout, or right after creation).
  int row;
  int col;
  /// ARGB32 value of a user-picked background color (supports transparency).
  /// Null means use the automatic hashed palette color.
  int? backgroundColor;

  /// Whether this app may reach the internet. Off by default; enforced by a
  /// CSP header from the app's local server (see network_policy.dart).
  bool networkAccess;

  /// Origins (`https://host[:port]`) this app may reach even while
  /// [networkAccess] is off.
  List<String> allowedOrigins;

  /// Pinned to the top of search results / the favourites filter.
  bool favourite;

  AppEntry({
    required this.id,
    required this.title,
    required this.folderName,
    required this.importedAt,
    required this.order,
    this.iconEmoji,
    this.iconImagePath,
    this.colSpan = 1,
    this.rowSpan = 1,
    this.row = -1,
    this.col = -1,
    this.backgroundColor,
    this.networkAccess = defaultNetworkAccess,
    List<String>? allowedOrigins,
    this.favourite = false,
  }) : allowedOrigins = allowedOrigins ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'iconEmoji': iconEmoji,
        'iconImagePath': iconImagePath,
        'folderName': folderName,
        'importedAt': importedAt.toIso8601String(),
        'order': order,
        'colSpan': colSpan,
        'rowSpan': rowSpan,
        'row': row,
        'col': col,
        'backgroundColor': backgroundColor,
        'networkAccess': networkAccess,
        'allowedOrigins': allowedOrigins,
        'favourite': favourite,
      };

  factory AppEntry.fromMap(Map<dynamic, dynamic> map) => AppEntry(
        id: map['id'] as String,
        title: map['title'] as String,
        folderName: map['folderName'] as String,
        importedAt: DateTime.parse(map['importedAt'] as String),
        order: map['order'] as int? ?? 0,
        iconEmoji: map['iconEmoji'] as String?,
        iconImagePath: map['iconImagePath'] as String?,
        colSpan: map['colSpan'] as int? ?? 1,
        rowSpan: map['rowSpan'] as int? ?? 1,
        row: map['row'] as int? ?? -1,
        col: map['col'] as int? ?? -1,
        backgroundColor: map['backgroundColor'] as int?,
        networkAccess: map['networkAccess'] as bool? ?? defaultNetworkAccess,
        allowedOrigins: (map['allowedOrigins'] as List?)?.cast<String>().toList(),
        favourite: map['favourite'] as bool? ?? false,
      );
}
