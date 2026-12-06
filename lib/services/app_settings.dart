import 'package:hive/hive.dart';

/// Small app-wide flags, in their own Hive box under the storage root (so
/// they're part of a backup like everything else).
class AppSettings {
  static const _boxName = 'settings';
  static const _onboardingSeenKey = 'onboardingSeen';
  static const _starterInstalledKey = 'starterPackInstalled';

  final Box _box;

  AppSettings._(this._box);

  static Future<AppSettings> open() async => AppSettings._(await Hive.openBox(_boxName));

  bool get onboardingSeen => _box.get(_onboardingSeenKey, defaultValue: false) as bool;
  Future<void> markOnboardingSeen() => _box.put(_onboardingSeenKey, true);

  /// Ids of starter-pack pages already installed, so installing the pack
  /// again only adds what's new (or what the user hasn't had yet).
  Set<String> get installedStarterIds =>
      ((_box.get(_starterInstalledKey) as List?) ?? const []).cast<String>().toSet();

  Future<void> addInstalledStarterIds(Iterable<String> ids) =>
      _box.put(_starterInstalledKey, {...installedStarterIds, ...ids}.toList()..sort());
}
