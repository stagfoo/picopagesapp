/// Per-app network access, enforced by the WebView itself through a
/// Content-Security-Policy header that [LocalAppServer] puts on every
/// response (see BRAINSTORM_INTERNET_TAP.md).
///
/// * Network off (the default) — the page can only reach its own local
///   server (`'self'`), plus `data:`/`blob:` URLs it makes itself, plus any
///   origins on its allowlist. `fetch`, XHR, WebSocket, `<img>`, `<script>`,
///   `<iframe>` and fonts to anywhere else are refused by the engine.
/// * Network on — no CSP at all, so the page behaves as in a normal browser.
///
/// Inline scripts/styles and `eval` stay allowed: every PicoPages app is a
/// self-contained HTML file, so blocking inline code would break them all
/// without making anything more private.
library;

/// The default for an app that has never had its network toggle touched.
/// "Nothing leaves the phone" unless the user turns the tap on.
const bool defaultNetworkAccess = false;

/// Builds the CSP header for an app, or null when no header should be sent
/// (network fully on). [allowedOrigins] must already be normalised with
/// [normaliseAllowedOrigin]; anything that isn't is dropped, so a stored
/// value can never inject its own CSP directives.
String? buildContentSecurityPolicy({
  required bool networkAccess,
  List<String> allowedOrigins = const [],
}) {
  if (networkAccess) return null;
  final extra = allowedOrigins
      .where((o) => normaliseAllowedOrigin(o) == o)
      .toSet()
      .toList()
    ..sort();
  final origins = extra.isEmpty ? '' : ' ${extra.join(' ')}';
  return [
    "default-src 'self' 'unsafe-inline' 'unsafe-eval' data: blob:$origins",
    "connect-src 'self' data: blob:$origins",
    "frame-src 'self' data: blob:$origins",
    "form-action 'self'$origins",
    "base-uri 'self'",
  ].join('; ');
}

/// Turns what a user types into the allowlist box ("api.example.com",
/// "https://example.com/some/path", "http://192.168.1.5:8080") into a bare
/// origin (`scheme://host[:port]`), or null if it isn't one.
///
/// Only http/https are accepted and the host may contain only letters,
/// digits, dots and hyphens (or be a `*.` wildcard subdomain), so the result
/// is always safe to splice into a CSP header.
String? normaliseAllowedOrigin(String input) {
  var text = input.trim().toLowerCase();
  if (text.isEmpty) return null;
  if (!text.contains('://')) text = 'https://$text';
  final Uri uri;
  try {
    uri = Uri.parse(text);
  } on FormatException {
    return null;
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.userInfo.isNotEmpty) return null;
  final host = uri.host;
  if (!RegExp(r'^(\*\.)?[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*$')
      .hasMatch(host)) {
    return null;
  }
  // A bare "*" or a single-label wildcard like "*.com" would be the whole
  // internet in disguise.
  if (host.startsWith('*.') && !host.substring(2).contains('.')) return null;
  final defaultPort = uri.scheme == 'https' ? 443 : 80;
  final port = uri.hasPort && uri.port != defaultPort ? ':${uri.port}' : '';
  return '${uri.scheme}://$host$port';
}
