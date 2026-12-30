// ============================================================================
// NeuroScript AI: Chat Learning Assistant
// File: lib/core/widgets/study_message.dart
//
// Renders an assistant reply. Markdown headings become small cards so the
// reply is split into clear chunks. Supports headings, bullets, numbered
// lists, bold text and right-to-left Urdu text.
// ============================================================================

import 'package:flutter/material.dart';

class _Block {
  _Block(this.kind, this.text, {this.level = 0});
  final String kind; // heading, subheading, bullet, number, paragraph
  final String text;
  final int level;
}

class _Section {
  _Section(this.title);
  final String title;
  final List<_Block> blocks = [];
}

List<_Section> _parse(String text) {
  final sections = <_Section>[];
  var current = _Section('');
  sections.add(current);
  for (final rawLine in text.replaceAll('\r\n', '\n').split('\n')) {
    final line = rawLine.trimRight();
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (trimmed.startsWith('## ')) {
      current = _Section(trimmed.substring(3).trim());
      sections.add(current);
      continue;
    }
    if (trimmed.startsWith('### ')) {
      current.blocks.add(_Block('subheading', trimmed.substring(4).trim()));
      continue;
    }
    if (trimmed == '---' || trimmed == '***') continue;
    final indent = line.length - line.trimLeft().length;
    final bullet = RegExp(r'^[-*•]\s+(.*)$').firstMatch(trimmed);
    if (bullet != null) {
      current.blocks.add(
        _Block('bullet', bullet.group(1)!.trim(), level: indent ~/ 2),
      );
      continue;
    }
    final number = RegExp(r'^(\d+)[.)]\s+(.*)$').firstMatch(trimmed);
    if (number != null) {
      current.blocks.add(
        _Block('number', '${number.group(1)}. ${number.group(2)!.trim()}'),
      );
      continue;
    }
    current.blocks.add(_Block('paragraph', trimmed));
  }
  sections.removeWhere((s) => s.title.isEmpty && s.blocks.isEmpty);
  return sections;
}

IconData _iconFor(String title) {
  final lower = title.toLowerCase();
  if (lower.contains('big picture') ||
      lower.contains('bari tasveer') ||
      title.contains('بڑی تصویر')) {
    return Icons.lightbulb_outline;
  }
  if (lower.contains('key idea') ||
      lower.contains('ahem khayal') ||
      title.contains('اہم خیالات')) {
    return Icons.format_list_bulleted;
  }
  if (lower.contains('step') ||
      lower.contains('qadam') ||
      title.contains('قدم')) {
    return Icons.stairs_outlined;
  }
  if (lower.contains('word') ||
      lower.contains('lafzon') ||
      title.contains('الفاظ')) {
    return Icons.spellcheck;
  }
  if (lower.contains('mind map') ||
      lower.contains('dimaghi') ||
      title.contains('ذہنی')) {
    return Icons.account_tree_outlined;
  }
  if (lower.contains('check') ||
      lower.contains('jaanche') ||
      lower.contains('question') ||
      title.contains('جانچیں')) {
    return Icons.quiz_outlined;
  }
  if (lower.contains('flashcard') || title.contains('فلیش')) {
    return Icons.style_outlined;
  }
  if (lower.contains('exam') ||
      lower.contains('imtihan') ||
      title.contains('امتحان')) {
    return Icons.school_outlined;
  }
  if (lower.contains('plan') ||
      lower.contains('tarteeb') ||
      title.contains('منصوبہ')) {
    return Icons.event_note_outlined;
  }
  if (lower.contains('answer') ||
      lower.contains('jawab') ||
      title.contains('جواب')) {
    return Icons.check_circle_outline;
  }
  return Icons.notes_outlined;
}

bool _isRtl(String text) => RegExp(r'[\u0600-\u06FF]').hasMatch(text);

/// Body text that renders **bold** parts without a markdown package.
class _RichText extends StatelessWidget {
  const _RichText(this.text, {this.style, this.rtl = false});
  final String text;
  final TextStyle? style;
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final parts = text.split('**');
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(
        TextSpan(
          text: parts[i],
          style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      textDirection: rtl ? TextDirection.rtl : null,
    );
  }
}

class StudyMessageBody extends StatelessWidget {
  const StudyMessageBody(
    this.text, {
    super.key,
    this.lineHeight = 1.55,
    this.letterSpacing = 0,
  });
  final String text;

  /// Reading line height chosen by the learner (1.3 to 2.0).
  final double lineHeight;

  /// Extra letter spacing chosen by the learner (0 to 2.0).
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sections = _parse(text);
    final bodyStyle = theme.textTheme.bodyLarge?.copyWith(
      height: lineHeight,
      letterSpacing: letterSpacing,
    );

    Widget blockWidget(_Block block, {double leftPad = 0}) {
      final rtl = _isRtl(block.text);
      switch (block.kind) {
        case 'subheading':
          return Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4, left: leftPad),
            child: _RichText(
              block.text,
              rtl: rtl,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        case 'bullet':
          return Padding(
            padding: EdgeInsets.only(
              left: leftPad + block.level * 16.0,
              bottom: 6,
            ),
            child: Row(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _RichText(block.text, rtl: rtl, style: bodyStyle),
                ),
              ],
            ),
          );
        case 'number':
          return Padding(
            padding: EdgeInsets.only(
              left: leftPad + block.level * 16.0,
              bottom: 6,
            ),
            child: _RichText(block.text, rtl: rtl, style: bodyStyle),
          );
        default:
          return Padding(
            padding: EdgeInsets.only(left: leftPad, bottom: 8),
            child: _RichText(block.text, rtl: rtl, style: bodyStyle),
          );
      }
    }

    final widgets = <Widget>[];
    for (final section in sections) {
      if (section.title.isEmpty) {
        for (final block in section.blocks) {
          widgets.add(blockWidget(block));
        }
        continue;
      }
      final rtlTitle = _isRtl(section.title);
      widgets.add(
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outline.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                textDirection: rtlTitle ? TextDirection.rtl : TextDirection.ltr,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      _iconFor(section.title),
                      size: 17,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      section.title,
                      textDirection: rtlTitle
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final block in section.blocks) blockWidget(block),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }
}

/// Converts markdown to plain text for reading aloud and copying.
String plainTextFromMarkdown(String markdown) {
  return markdown
      .replaceAll('**', '')
      .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*[-*•]\s+', multiLine: true), '')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
