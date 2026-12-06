import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/import_service.dart';

/// What the paste sheet hands back: the cleaned HTML and an optional title.
class PastedPage {
  final String html;
  final String? title;
  const PastedPage(this.html, this.title);
}

/// "Create from pasted HTML": closes the loop with the copy-the-prompt-out
/// flow. Pre-fills from the clipboard when it holds HTML (or an AI reply
/// with a ```html block), so the usual path is open sheet → Create.
///
/// [initialText] (e.g. HTML shared in from another app) is used instead of
/// the clipboard when given.
Future<PastedPage?> showPasteHtmlSheet(BuildContext context, {String? initialText}) async {
  String? fromClipboard;
  if (initialText != null) {
    fromClipboard = extractHtmlFromPaste(initialText) ?? initialText;
  } else {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    fromClipboard = clip?.text == null ? null : extractHtmlFromPaste(clip!.text!);
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<PastedPage>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _PasteHtmlSheet(initialHtml: fromClipboard ?? ''),
  );
}

class _PasteHtmlSheet extends StatefulWidget {
  final String initialHtml;
  const _PasteHtmlSheet({required this.initialHtml});

  @override
  State<_PasteHtmlSheet> createState() => _PasteHtmlSheetState();
}

class _PasteHtmlSheetState extends State<_PasteHtmlSheet> {
  late final _html = TextEditingController(text: widget.initialHtml);
  late final _title = TextEditingController(text: titleFromHtml(widget.initialHtml) ?? '');
  String? _error;

  @override
  void dispose() {
    _html.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clip?.text ?? '';
    final html = extractHtmlFromPaste(text) ?? text;
    setState(() {
      _html.text = html;
      if (_title.text.trim().isEmpty) _title.text = titleFromHtml(html) ?? '';
      _error = null;
    });
  }

  void _create() {
    final html = extractHtmlFromPaste(_html.text);
    if (html == null) {
      setState(() => _error = "That doesn't look like HTML — paste the whole page the AI gave you");
      return;
    }
    final title = _title.text.trim();
    Navigator.pop(context, PastedPage(html, title.isEmpty ? null : title));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Create from pasted HTML',
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  TextButton.icon(
                    onPressed: _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste, size: 18),
                    label: const Text('Paste'),
                  ),
                ],
              ),
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Name (optional)', isDense: true),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 220,
                child: TextField(
                  controller: _html,
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: InputDecoration(
                    hintText: '<!DOCTYPE html>…',
                    border: const OutlineInputBorder(),
                    errorText: _error,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                  FilledButton(onPressed: _create, child: const Text('Create')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
