import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../models/app_entry.dart';
import '../services/app_repository.dart';
import '../services/local_server.dart';
import '../services/navigation_policy.dart';
import '../services/network_policy.dart';
import '../widgets/allowed_origins_sheet.dart';

class WebviewScreen extends StatefulWidget {
  final AppEntry entry;
  final AppRepository repository;

  const WebviewScreen({
    super.key,
    required this.entry,
    required this.repository,
  });

  @override
  State<WebviewScreen> createState() => _WebviewScreenState();
}

class _WebviewScreenState extends State<WebviewScreen> {
  LocalAppServer? _server;
  WebViewController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _launch();
  }

  Future<void> _launch() async {
    try {
      final folder = widget.repository.folderFor(widget.entry);
      final server = LocalAppServer(
        appId: widget.entry.id,
        rootDir: folder,
        contentSecurityPolicy: _currentPolicy(),
      );
      final port = await server.start();

      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        // Without this, an outbound link replaces the imported app with a
        // web page inside its own sandbox, with no way back but the back
        // button and no address bar to show where you ended up.
        ..setNavigationDelegate(NavigationDelegate(
          onNavigationRequest: (request) => _decide(request, port),
        ))
        ..loadRequest(Uri.parse('http://127.0.0.1:$port/index.html'));

      // Android WebView needs this explicitly wired up, or tapping any
      // <input type="file"> silently does nothing — no error, no dialog.
      final platform = controller.platform;
      if (platform is AndroidWebViewController) {
        await platform.setOnShowFileSelector(_showFileSelector);
      }

      setState(() {
        _server = server;
        _controller = controller;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  String? _currentPolicy() => buildContentSecurityPolicy(
        networkAccess: widget.entry.networkAccess,
        allowedOrigins: widget.entry.allowedOrigins,
      );

  /// Saves the entry's network settings, points the running server at the
  /// new policy and reloads, so the change applies to the page straight away.
  Future<void> _applyNetworkChange() async {
    await widget.repository.updateApp(widget.entry);
    _server?.contentSecurityPolicy = _currentPolicy();
    await _controller?.reload();
    if (mounted) setState(() {});
  }

  Future<void> _toggleNetwork() async {
    widget.entry.networkAccess = !widget.entry.networkAccess;
    await _applyNetworkChange();
    if (!mounted) return;
    final allowed = widget.entry.allowedOrigins.length;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(widget.entry.networkAccess
            ? 'Internet on for this app'
            : allowed == 0
                ? 'Internet off — this app stays on the phone'
                : 'Internet off — except $allowed allowed site${allowed == 1 ? '' : 's'}'),
      ));
  }

  Future<void> _editAllowedOrigins() async {
    final result = await showAllowedOriginsEditor(
      context,
      appTitle: widget.entry.title,
      initial: widget.entry.allowedOrigins,
    );
    if (result == null) return;
    widget.entry.allowedOrigins = result;
    await _applyNetworkChange();
  }

  NavigationDecision _decide(NavigationRequest request, int port) {
    switch (decideNavigation(
      url: request.url,
      isMainFrame: request.isMainFrame,
      serverPort: port,
    )) {
      case NavigationAction.allow:
        return NavigationDecision.navigate;
      case NavigationAction.block:
        return NavigationDecision.prevent;
      case NavigationAction.openExternally:
        _openExternally(Uri.parse(request.url));
        return NavigationDecision.prevent;
    }
  }

  Future<void> _openExternally(Uri uri) async {
    // A link to an app that isn't installed throws here (the same case that
    // is an uncaught ActivityNotFoundException in a bare startActivity), and
    // a dead link shouldn't take the imported app down with it.
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nothing on this device opens $uri')),
      );
    }
  }

  Future<List<String>> _showFileSelector(FileSelectorParams params) async {
    final imageOnly = params.acceptTypes.isNotEmpty &&
        params.acceptTypes.every((t) => t.startsWith('image/'));
    final result = await FilePicker.platform.pickFiles(
      type: imageOnly ? FileType.image : FileType.any,
      allowMultiple: params.mode == FileSelectorMode.openMultiple,
    );
    if (result == null) return [];
    return result.files
        .where((f) => f.path != null)
        .map((f) => Uri.file(f.path!).toString())
        .toList();
  }

  @override
  void dispose() {
    _server?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry.title),
        actions: [
          IconButton(
            icon: Icon(widget.entry.networkAccess
                ? Icons.wifi
                : widget.entry.allowedOrigins.isEmpty
                    ? Icons.wifi_off
                    : Icons.wifi_lock),
            tooltip: widget.entry.networkAccess
                ? 'Internet on — tap to turn off'
                : 'Internet off — tap to turn on',
            onPressed: _toggleNetwork,
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'allowlist') _editAllowedOrigins();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'allowlist',
                child: Text('Allowed sites (${widget.entry.allowedOrigins.length})'),
              ),
            ],
          ),
        ],
      ),
      body: _error != null
          ? Center(child: Text('Failed to launch: $_error'))
          : _controller == null
              ? const Center(child: CircularProgressIndicator())
              : WebViewWidget(controller: _controller!),
    );
  }
}
