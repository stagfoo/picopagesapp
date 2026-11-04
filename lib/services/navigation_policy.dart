/// What the WebView should do with a navigation an imported app just started.
enum NavigationAction {
  /// Load it in the WebView, as normal page content.
  allow,

  /// Hand it to whatever app on the device handles that scheme.
  openExternally,

  /// Refuse it outright — neither loaded nor passed to another app.
  block,
}

/// Decides whether a navigation stays inside an imported app's sandbox.
///
/// Each app is served from 127.0.0.1 on its own random port, so the origin —
/// port included — *is* the app. Another app's server on the same device is
/// as foreign here as the open internet, which is why [serverPort] is part of
/// the check and not just the host.
NavigationAction decideNavigation({
  required String url,
  required bool isMainFrame,
  required int serverPort,
}) {
  final uri = Uri.tryParse(url);
  if (uri == null) return NavigationAction.block;

  if (_isSandboxOrigin(uri, serverPort)) return NavigationAction.allow;

  // Resolved inside the page and can't reach the network or another app.
  if (uri.scheme == 'about' || uri.scheme == 'data' || uri.scheme == 'blob') {
    return NavigationAction.allow;
  }

  // A subframe is page content, not something the user chose to tap, so it
  // must never be able to throw them into another app. Ordinary embeds still
  // load in place.
  if (!isMainFrame) {
    return (uri.scheme == 'http' || uri.scheme == 'https')
        ? NavigationAction.allow
        : NavigationAction.block;
  }

  // Only real, user-meaningful links get handed off. intent:// is absent on
  // purpose: it can name an arbitrary component by class and is the standard
  // way a hostile page escapes a WebView. Anything unrecognised is refused
  // rather than forwarded, because a scheme with no host (mailto:, tel:,
  // intent:) sails straight through a host-only check like `host != localhost`.
  const handoffSchemes = {'http', 'https', 'mailto', 'tel', 'sms'};
  if (!handoffSchemes.contains(uri.scheme)) return NavigationAction.block;

  return NavigationAction.openExternally;
}

bool _isSandboxOrigin(Uri uri, int serverPort) =>
    uri.scheme == 'http' &&
    (uri.host == '127.0.0.1' || uri.host == 'localhost') &&
    uri.port == serverPort;
