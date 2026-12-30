// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/widgets/chat_bubble.dart
//
// Chat bubble widgets. The assistant speaks on the left in a light card. The
// student speaks on the right in a tinted rounded bubble.
// ============================================================================

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Round badge that stands for the study assistant.
class TutorAvatar extends StatelessWidget {
  const TutorAvatar({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppTheme.headerGradient(scheme),
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: size * 0.52,
      ),
    );
  }
}

/// One message in a chat.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.child,
    this.fromUser = false,
    this.label,
    this.labelIcon,
    this.labelColor,
  });

  final Widget child;
  final bool fromUser;
  final String? label;
  final IconData? labelIcon;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (fromUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.84,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(6),
              ),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
            ),
            child: child,
          ),
        ),
      );
    }

    final accent = labelColor ?? scheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: TutorAvatar(size: 30),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 2),
                    child: Row(
                      children: [
                        Icon(
                          labelIcon ?? Icons.auto_awesome_outlined,
                          size: 14,
                          color: accent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            label!,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
