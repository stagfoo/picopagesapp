import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/import_service.dart';

void main() {
  group('extractHtmlFromPaste', () {
    test('takes plain HTML as-is', () {
      expect(extractHtmlFromPaste('  <!DOCTYPE html><html><body>x</body></html>\n'),
          '<!DOCTYPE html><html><body>x</body></html>');
    });

    test('unwraps a fenced block from an AI reply', () {
      const reply = 'Here is your app:\n\n```html\n<!doctype html>\n<html><body>hi</body></html>\n```\n\nEnjoy!';
      expect(extractHtmlFromPaste(reply), '<!doctype html>\n<html><body>hi</body></html>');
    });

    test('prefers the block that is a whole document', () {
      const reply = '```css\nbody{}\n```\nand\n```\n<html><body>doc</body></html>\n```';
      expect(extractHtmlFromPaste(reply), '<html><body>doc</body></html>');
    });

    test('rejects text that is not HTML', () {
      expect(extractHtmlFromPaste('just some words'), isNull);
      expect(extractHtmlFromPaste(''), isNull);
    });
  });

  group('titleFromHtml', () {
    test('reads the title tag', () {
      expect(titleFromHtml('<head><title>\n  Taiko  Drum </title></head>'), 'Taiko Drum');
    });

    test('null when missing or empty', () {
      expect(titleFromHtml('<html></html>'), isNull);
      expect(titleFromHtml('<title> </title>'), isNull);
    });
  });
}
