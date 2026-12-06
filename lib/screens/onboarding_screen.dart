import 'package:flutter/material.dart';

import '../widgets/pink_bloom_background.dart';

/// The one-screen first-run welcome: what PicoPages is and what it promises.
/// [onDone] is called with true when the user also wants the starter pack.
class OnboardingScreen extends StatelessWidget {
  final bool starterPackAvailable;
  final void Function(bool installStarterPack) onDone;

  const OnboardingScreen({
    super.key,
    required this.starterPackAvailable,
    required this.onDone,
  });

  static const _points = [
    (Icons.cloud_off_outlined, 'Offline', 'Pages run on your phone. Their internet is off unless you turn it on, one page at a time.'),
    (Icons.lock_outline, 'Private', 'No analytics, no tracking. Nothing you add is uploaded anywhere.'),
    (Icons.folder_outlined, 'Your files', 'Every page is a plain HTML file you own. Share it, back it up, take it with you.'),
    (Icons.person_off_outlined, 'No account', 'Nothing to sign up for and nothing to log in to.'),
  ];

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF3F3A52);
    const muted = Color(0xFF8A879B);
    const accent = Color(0xFF8E6FE0);
    return Scaffold(
      body: PinkBloomBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x26B43C8C), blurRadius: 18, offset: Offset(0, 6)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PicoPages',
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: ink)),
                      const SizedBox(height: 4),
                      const Text('A little shelf for self-contained web pages: games, tools, flashcards, anything in one HTML file.',
                          style: TextStyle(fontSize: 14, color: muted, height: 1.35)),
                      const SizedBox(height: 18),
                      for (final (icon, title, body) in _points)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(icon, size: 20, color: accent),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title,
                                        style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
                                    const SizedBox(height: 2),
                                    Text(body, style: const TextStyle(fontSize: 13, color: muted, height: 1.3)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      if (starterPackAvailable) ...[
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: accent),
                            onPressed: () => onDone(true),
                            child: const Text('Start with a few pages'),
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: () => onDone(false),
                            child: const Text('Start empty', style: TextStyle(color: accent)),
                          ),
                        ),
                      ] else
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: accent),
                            onPressed: () => onDone(false),
                            child: const Text('Get started'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
