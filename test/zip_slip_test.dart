import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/import_service.dart';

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
      expect(safeZipEntryPath('C:/Windows/evil.dll'), isNull);
    });

    test('rejects empty names', () {
      expect(safeZipEntryPath(''), isNull);
      expect(safeZipEntryPath('./'), isNull);
    });
  });
}
