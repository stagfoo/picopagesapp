import 'package:flutter/material.dart';

import '../models/app_entry.dart';
import 'icon_picker.dart';

/// Visual content for an app's grid cell — sizing/interaction is handled by
/// the OrganizeTile wrapper around this.
class AppTileContent extends StatelessWidget {
  final AppEntry entry;

  /// Search results lay every page out 1x1, so labels stay small there.
  final bool compact;

  const AppTileContent({super.key, required this.entry, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final icon = AppIconWidget(
      id: entry.id,
      fallbackTitle: entry.title,
      emoji: entry.iconEmoji,
      imagePath: entry.iconImagePath,
      bigLabel: !compact && (entry.colSpan > 1 || entry.rowSpan > 1),
      backgroundColor: entry.backgroundColor != null ? Color(entry.backgroundColor!) : null,
    );
    if (!entry.favourite) return icon;
    return Stack(
      fit: StackFit.expand,
      children: [
        icon,
        const Positioned(
          top: 4,
          right: 4,
          child: Icon(Icons.star, size: 14, color: Colors.white, shadows: [
            Shadow(color: Color(0x66241836), blurRadius: 4),
          ]),
        ),
      ],
    );
  }
}
