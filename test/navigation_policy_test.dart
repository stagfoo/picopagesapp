import 'package:flutter_test/flutter_test.dart';
import 'package:picopages/services/navigation_policy.dart';

const _port = 45231;

NavigationAction decide(String url, {bool isMainFrame = true}) =>
    decideNavigation(url: url, isMainFrame: isMainFrame, serverPort: _port);

void main() {
  group('the app itself', () {
    test('its own origin loads in the WebView', () {
      expect(decide('http://127.0.0.1:$_port/index.html'),
          NavigationAction.allow);
      expect(decide('http://localhost:$_port/page/two.html'),
          NavigationAction.allow);
      expect(decide('http://127.0.0.1:$_port/sets/cats/1.png'),
          NavigationAction.allow);
    });

    test('another app on another port is not this app', () {
      expect(decide('http://127.0.0.1:${_port + 1}/index.html'),
          NavigationAction.openExternally);
    });

    test('loopback over https is not the local server', () {
      expect(decide('https://127.0.0.1:$_port/index.html'),
          NavigationAction.openExternally);
    });
  });

  group('outbound links', () {
    test('web links are handed to the system browser', () {
      expect(decide('https://dumbui.wtf'), NavigationAction.openExternally);
      expect(decide('http://example.com/x'), NavigationAction.openExternally);
    });

    test('contact links are handed off too', () {
      expect(decide('mailto:a@b.com'), NavigationAction.openExternally);
      expect(decide('tel:+61400000000'), NavigationAction.openExternally);
      expect(decide('sms:+61400000000'), NavigationAction.openExternally);
    });
  });

  group('schemes a host-only check would leak', () {
    test('intent:// is refused, not forwarded', () {
      expect(
        decide('intent://scan/#Intent;scheme=zxing;package=com.evil;end'),
        NavigationAction.block,
      );
    });

    test('other app schemes are refused', () {
      expect(decide('file:///etc/passwd'), NavigationAction.block);
      expect(decide('content://media/external/images/1'),
          NavigationAction.block);
      expect(decide('javascript:alert(1)'), NavigationAction.block);
      expect(decide('market://details?id=com.whatever'),
          NavigationAction.block);
    });

    test('unparseable input is refused', () {
      expect(decide('http://[oops'), NavigationAction.block);
    });
  });

  group('in-page schemes', () {
    test('about/data/blob stay in the WebView', () {
      expect(decide('about:blank'), NavigationAction.allow);
      expect(decide('data:text/html,<p>hi'), NavigationAction.allow);
      expect(decide('blob:http://127.0.0.1:$_port/abc'),
          NavigationAction.allow);
    });
  });

  group('subframes', () {
    test('an embed loads in place rather than launching an app', () {
      expect(decide('https://youtube.com/embed/x', isMainFrame: false),
          NavigationAction.allow);
    });

    test('a subframe can never hand off to another app', () {
      expect(decide('mailto:a@b.com', isMainFrame: false),
          NavigationAction.block);
      expect(decide('intent://x', isMainFrame: false), NavigationAction.block);
    });

    test('the app serving its own subframe is still allowed', () {
      expect(decide('http://127.0.0.1:$_port/frame.html', isMainFrame: false),
          NavigationAction.allow);
    });
  });
}
