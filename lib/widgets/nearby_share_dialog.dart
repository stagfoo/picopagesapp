import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/nearby_share.dart';

/// Runs a "Share nearby" session for as long as this dialog is open: shows
/// the QR ticket, counts downloads, and stops the server when closed (or
/// after [_sessionLength], so a forgotten dialog doesn't serve forever).
Future<void> showNearbyShareDialog(
  BuildContext context, {
  required Directory folder,
  required String title,
  required File bundle,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NearbyShareDialog(folder: folder, title: title, bundle: bundle),
  );
}

class _NearbyShareDialog extends StatefulWidget {
  final Directory folder;
  final String title;
  final File bundle;

  const _NearbyShareDialog({required this.folder, required this.title, required this.bundle});

  @override
  State<_NearbyShareDialog> createState() => _NearbyShareDialogState();
}

class _NearbyShareDialogState extends State<_NearbyShareDialog> {
  static const _sessionLength = Duration(minutes: 10);

  NearbyShareServer? _server;
  String? _url;
  String? _error;
  int _downloads = 0;
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final address = await findLanAddress();
      if (address == null) {
        setState(() => _error = 'Connect to Wi-Fi first. Sharing nearby only works on the same network.');
        return;
      }
      final server = NearbyShareServer(folder: widget.folder, title: widget.title, bundle: widget.bundle)
        ..onDownload = () {
          if (mounted) setState(() => _downloads++);
        };
      await server.start();
      if (!mounted) {
        await server.stop();
        return;
      }
      _timeout = Timer(_sessionLength, _close);
      setState(() {
        _server = server;
        _url = server.urlFor(address);
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start sharing: $e');
    }
  }

  void _close() {
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _server?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    return AlertDialog(
      title: Text('Share "${widget.title}" nearby'),
      content: SizedBox(
        width: 280,
        child: _error != null
            ? Text(_error!)
            : url == null
                ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Your friend scans this with their camera while on the same Wi-Fi. '
                        'They can try the page in their browser or download it.',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.all(8),
                        child: QrImageView(data: url, size: 200),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => Clipboard.setData(ClipboardData(text: url)),
                        child: SelectableText(url,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 11)),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _downloads == 0
                            ? 'Sharing stops when you close this.'
                            : 'Downloaded $_downloads time${_downloads == 1 ? '' : 's'}. '
                                'Sharing stops when you close this.',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF8A879B)),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
      ),
      actions: [
        FilledButton(onPressed: _close, child: Text(_error != null ? 'Close' : 'Stop sharing')),
      ],
    );
  }
}
