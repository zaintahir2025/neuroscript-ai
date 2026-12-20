// ============================================================================
// NeuroScript AI: Learning Assistant for Students with Dyslexia, ADHD, and Autism
// File: lib/core/widgets/card_tile.dart
//
// Description:
//   Reusable card tile for displaying a title, supporting content, and optional
//   actions in a consistent visual container.
//
// Key Concepts:
//   - Visual Grouping: Places related card content within one container.
//   - Accessible InkWell: Provides tactile, visible ripple feedback on tap while
//     maintaining the card's rounded border radius.
//   - Badge Annotation: Displays verification statuses (e.g., 'Verified', 'Seed')
//     using high-contrast tags with border outlines.
// ============================================================================

import 'package:flutter/material.dart';

/// A reusable card tile offering clean visual chunking and interactive tap states.
class CardTile extends StatelessWidget {
  const CardTile({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.leading,
    this.onTap,
    this.badgeText,
    this.badgeColor,
    this.margin,
    this.padding,
  });

  /// The primary header text of the card.
  final String title;

  /// Optional descriptive text placed directly beneath the title.
  final String? subtitle;

  /// Optional trailing widget (e.g. chevron or count indicator) on the far right.
  final Widget? trailing;

  /// Optional leading icon or avatar on the far left.
  final Widget? leading;

  /// Callback executed when the card is tapped.
  final VoidCallback? onTap;

  /// Optional status tag text displayed above the title.
  final String? badgeText;

  /// Background and border tint for the badge tag.
  final Color? badgeColor;

  /// Optional external margin around the card tile.
  final EdgeInsetsGeometry? margin;

  /// Optional internal padding inside the card tile.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accessibilityLabel = [
      badgeText,
      title,
      subtitle,
    ].whereType<String>().where((part) => part.isNotEmpty).join('. ');

    return Semantics(
      button: onTap != null,
      label: accessibilityLabel,
      hint: onTap == null ? null : 'Opens this study set',
      child: Card(
        margin:
            margin ?? const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: padding ?? const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 14)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (badgeText != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          margin: const EdgeInsets.only(bottom: 6),
                          decoration: BoxDecoration(
                            color: (badgeColor ?? colorScheme.secondary)
                                .withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: badgeColor ?? colorScheme.secondary,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            badgeText!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: badgeColor ?? colorScheme.secondary,
                            ),
                          ),
                        ),
                      ],
                      Text(
                        title,
                        style: theme.textTheme.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.75,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
