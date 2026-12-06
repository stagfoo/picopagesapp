import 'package:flutter/material.dart';

import '../services/network_policy.dart';

/// Edits an app's network allowlist: the sites it may reach while its
/// internet toggle is off. Returns the new list, or null if cancelled.
Future<List<String>?> showAllowedOriginsEditor(
  BuildContext context, {
  required String appTitle,
  required List<String> initial,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _AllowedOriginsSheet(appTitle: appTitle, initial: initial),
  );
}

class _AllowedOriginsSheet extends StatefulWidget {
  final String appTitle;
  final List<String> initial;

  const _AllowedOriginsSheet({required this.appTitle, required this.initial});

  @override
  State<_AllowedOriginsSheet> createState() => _AllowedOriginsSheetState();
}

class _AllowedOriginsSheetState extends State<_AllowedOriginsSheet> {
  late final List<String> _origins = [...widget.initial];
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final origin = normaliseAllowedOrigin(_controller.text);
    if (origin == null) {
      setState(() => _error = 'Enter a site like api.example.com or https://example.com');
      return;
    }
    setState(() {
      if (!_origins.contains(origin)) _origins.add(origin);
      _controller.clear();
      _error = null;
    });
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Allowed sites', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                '"${widget.appTitle}" can reach only these sites while its internet '
                'is off. Everything else stays blocked.',
                style: const TextStyle(fontSize: 12, color: Color(0xFF8A879B)),
              ),
              const SizedBox(height: 12),
              if (_origins.isEmpty)
                const Text('No sites yet.', style: TextStyle(fontSize: 13)),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final origin in _origins)
                    InputChip(
                      label: Text(origin, style: const TextStyle(fontSize: 12)),
                      onDeleted: () => setState(() => _origins.remove(origin)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      decoration: InputDecoration(
                        hintText: 'api.example.com',
                        errorText: _error,
                        isDense: true,
                      ),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.add), tooltip: 'Add site', onPressed: _add),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, _origins),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
