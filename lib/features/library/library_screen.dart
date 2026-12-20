// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/features/library/library_screen.dart
//
// Description:
//   Central study dashboard and lesson library screen (WP2.4).
//   Features comprehensive search, multi-criteria filtering, sorting,
//   review due metrics, note provenance & transcript details sheet,
//   concept map launcher, and soft-delete/recovery workflows.
//
// Key Concepts:
//   - Reactive Dashboard State: Watches `allLessonsProvider`,
//     `schedulerMetricsProvider`, and `deletedLessonsProvider` via Riverpod.
//   - Soft-Delete & Recovery: Moves lessons to Recently Deleted (`isDeleted`)
//     with instant badge updates, restore, or permanent cascading purge.
//   - Note Provenance Inspection: Exposes raw OCR transcript and SHA-256
//     document hash directly from each study unit card.
// ============================================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/card_tile.dart';
import '../../core/widgets/section_header.dart';
import '../../data/repositories/repository_interfaces.dart';
import '../providers.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All'; // 'All', 'Due Today', 'Caught up'
  String _selectedSort =
      'Default'; // 'Default', 'Title', 'Due Count', 'Card Count'

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final config = ref.watch(appConfigProvider);
    final profileAsync = ref.watch(activeProfileProvider);
    final lessonsAsync = ref.watch(allLessonsProvider);
    final metricsAsync = ref.watch(schedulerMetricsProvider);
    final deletedAsync = ref.watch(deletedLessonsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/branding/app_icon_512.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.psychology, size: 28),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'NeuroScript AI',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 480 &&
              MediaQuery.textScalerOf(context).scale(1) < 1.5)
            profileAsync.when(
              data: (p) => p == null
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: colorScheme.primary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          p.displayName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.description_outlined),
            tooltip: 'Saved scans',
            onPressed: () => context.push('/library/scans'),
          ),
          IconButton(
            icon: Badge(
              isLabelVisible: (deletedAsync.asData?.value.length ?? 0) > 0,
              label: Text('${deletedAsync.asData?.value.length ?? 0}'),
              child: const Icon(Icons.delete_sweep_outlined),
            ),
            tooltip: 'Recently Deleted Sets',
            onPressed: () => _showRecentlyDeletedSheet(
              context,
              ref,
              deletedAsync.asData?.value ?? [],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: const Icon(Icons.more_horiz),
            onSelected: (value) {
              switch (value) {
                case 'maps':
                  _showConceptMapPicker(context, ref);
                case 'scan_ocr':
                  _showOcrSourceSheet(context);
                case 'progress':
                  context.push('/progress');
                case 'settings':
                  context.push('/settings');
              }
            },
            itemBuilder: (context) => [
              if (config.enableCapture)
                const PopupMenuItem(
                  value: 'scan_ocr',
                  child: ListTile(
                    leading: Icon(Icons.document_scanner_outlined),
                    title: Text('Scan Notes (OCR)'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              const PopupMenuItem(
                value: 'maps',
                child: ListTile(
                  leading: Icon(Icons.account_tree_outlined),
                  title: Text('Concept maps'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'progress',
                child: ListTile(
                  leading: Icon(Icons.bar_chart_outlined),
                  title: Text('Progress'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Settings'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: config.enableCapture
          ? FloatingActionButton.extended(
              onPressed: () {
                _showOcrSourceSheet(context);
              },
              icon: const Icon(Icons.camera_alt),
              label: const Text('Scan Note'),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(allLessonsProvider);
            ref.invalidate(schedulerMetricsProvider);
          },
          child: LayoutBuilder(
            builder: (context, viewportConstraints) {
              final double horizontalPadding;
              if (viewportConstraints.maxWidth > 1400) {
                horizontalPadding = (viewportConstraints.maxWidth - 1320) / 2;
              } else if (viewportConstraints.maxWidth > 768) {
                horizontalPadding = 32.0;
              } else {
                horizontalPadding = 16.0;
              }

              return ListView(
                padding: EdgeInsets.only(
                  left: horizontalPadding,
                  right: horizontalPadding,
                  top: 12,
                  bottom: 96,
                ),
                children: [
                  // Study Dashboard Banner
                  metricsAsync.when(
                    data: (metrics) => Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppTheme.headerGradient(colorScheme),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.primary.withValues(alpha: 0.25),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      metrics.dueToday == 0
                                          ? 'You’re all caught up'
                                          : '${metrics.dueToday} cards ready to review',
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${metrics.masteredCards} of ${metrics.totalCards} cards mastered',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: Colors.white.withValues(
                                              alpha: 0.9,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  metrics.dueToday == 0
                                      ? Icons.check_circle_outline
                                      : Icons.alarm_on,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _bannerPill('Box 5: ${metrics.masteredCards}'),
                              _bannerPill('Total: ${metrics.totalCards}'),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: metrics.dueToday > 0
                                ? () => _showDueLessonPicker(
                                    context,
                                    lessonsAsync.asData?.value ?? const [],
                                  )
                                : () => _showOcrSourceSheet(context),
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.16,
                              ),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(48, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: Icon(
                              metrics.dueToday > 0
                                  ? Icons.play_arrow
                                  : Icons.add_a_photo_outlined,
                            ),
                            label: Text(
                              metrics.dueToday > 0
                                  ? 'Choose a set to study'
                                  : 'Add notes to study',
                            ),
                          ),
                        ],
                      ),
                    ),
                    loading: () => const SizedBox(height: 90),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 14),

                  if (config.demoEnabled &&
                      (lessonsAsync.asData?.value.isNotEmpty ?? false)) ...[
                    FilledButton.tonalIcon(
                      onPressed: () => _showDueLessonPicker(
                        context,
                        lessonsAsync.asData!.value,
                        assistant: true,
                      ),
                      icon: const Icon(Icons.forum_outlined),
                      label: const Text('Study assistant'),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Search and Filter Bar
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            labelText: 'Search study sets',
                            hintText: 'Search by lesson title',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onChanged: (val) {
                            setState(() => _searchQuery = val.trim());
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      PopupMenuButton<String>(
                        tooltip: 'Sort lessons ($_selectedSort)',
                        icon: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: colorScheme.outline.withValues(alpha: 0.3),
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.sort,
                            color: colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        onSelected: (val) =>
                            setState(() => _selectedSort = val),
                        itemBuilder: (ctx) => [
                          const PopupMenuItem(
                            value: 'Default',
                            child: Text('Default Order'),
                          ),
                          const PopupMenuItem(
                            value: 'Title',
                            child: Text('Title (A-Z)'),
                          ),
                          const PopupMenuItem(
                            value: 'Due Count',
                            child: Text('Due Cards (Highest First)'),
                          ),
                          const PopupMenuItem(
                            value: 'Card Count',
                            child: Text('Total Cards (Highest First)'),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Filter Chips
                  Wrap(
                    spacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: _selectedFilter == 'All',
                        onSelected: (_) =>
                            setState(() => _selectedFilter = 'All'),
                      ),
                      FilterChip(
                        label: const Text('Due Today'),
                        selected: _selectedFilter == 'Due Today',
                        onSelected: (_) =>
                            setState(() => _selectedFilter = 'Due Today'),
                      ),
                      FilterChip(
                        label: const Text('Caught up'),
                        selected: _selectedFilter == 'Caught up',
                        onSelected: (_) =>
                            setState(() => _selectedFilter = 'Caught up'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  const SectionHeader(title: 'My Study Lessons'),

                  // Lessons List
                  lessonsAsync.when(
                    data: (lessons) {
                      if (lessons.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 48),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_stories_outlined,
                                  size: 64,
                                  color: colorScheme.outline,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No lessons found in library.',
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Restore a study set from Recently Deleted or open Saved scans to read your notes.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 16),
                                if (config.enableCapture)
                                  FilledButton.icon(
                                    icon: const Icon(Icons.document_scanner),
                                    label: const Text('Scan Notes (OCR)'),
                                    onPressed: () =>
                                        _showOcrSourceSheet(context),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }

                      // Apply search filter
                      var filtered = lessons.where((l) {
                        if (_searchQuery.isNotEmpty &&
                            !l.title.toLowerCase().contains(
                              _searchQuery.toLowerCase(),
                            )) {
                          return false;
                        }
                        if (_selectedFilter == 'Due Today' && l.dueCount == 0) {
                          return false;
                        }
                        if (_selectedFilter == 'Caught up' && l.dueCount > 0) {
                          return false;
                        }
                        return true;
                      }).toList();

                      // Apply sorting
                      if (_selectedSort == 'Title') {
                        filtered.sort((a, b) => a.title.compareTo(b.title));
                      } else if (_selectedSort == 'Due Count') {
                        filtered.sort(
                          (a, b) => b.dueCount.compareTo(a.dueCount),
                        );
                      } else if (_selectedSort == 'Card Count') {
                        filtered.sort(
                          (a, b) => b.cardCount.compareTo(a.cardCount),
                        );
                      }

                      if (filtered.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  Icons.filter_list_off,
                                  size: 48,
                                  color: colorScheme.outline,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _searchQuery.isNotEmpty
                                      ? 'No lessons match "$_searchQuery"'
                                      : _selectedFilter == 'Due Today'
                                      ? 'No cards are due today.'
                                      : 'You’re caught up in every set.',
                                  style: theme.textTheme.titleMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchQuery = '';
                                      _selectedFilter = 'All';
                                    });
                                  },
                                  child: const Text('Reset Search & Filters'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final textScale = MediaQuery.textScalerOf(context)
                              .scale(1.0);
                          final int columns;
                          if (constraints.maxWidth >= 960 && textScale < 1.4) {
                            columns = 3;
                          } else if (constraints.maxWidth >= 600 &&
                              textScale < 1.4) {
                            columns = 2;
                          } else {
                            columns = 1;
                          }

                          if (columns > 1) {
                            final extent = (148.0 * textScale).clamp(
                              148.0,
                              320.0,
                            );
                            return GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: columns,
                                    mainAxisExtent: extent,
                                    crossAxisSpacing: 14,
                                    mainAxisSpacing: 14,
                                  ),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final l = filtered[index];
                                return CardTile(
                                  margin: EdgeInsets.zero,
                                  title: l.title,
                                  subtitle:
                                      '${l.source == "cloud"
                                          ? "Gemini · "
                                          : l.source == "device"
                                          ? "On device · "
                                          : l.source == "mock"
                                          ? "Demo generator · "
                                          : ""}${l.cardCount} cards • ${l.dueCount} due today',
                                  leading: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.menu_book,
                                      color: colorScheme.primary,
                                      size: 22,
                                    ),
                                  ),
                                  trailing: _buildLessonCardTrailing(
                                    context,
                                    ref,
                                    l,
                                    colorScheme,
                                  ),
                                  onTap: () {
                                    context.push('/lesson/${l.lessonId}');
                                  },
                                );
                              },
                            );
                          }

                          return Column(
                            children: filtered.map((l) {
                              return CardTile(
                                title: l.title,
                                subtitle:
                                    '${l.source == "cloud"
                                        ? "Gemini · "
                                        : l.source == "device"
                                        ? "On device · "
                                        : l.source == "mock"
                                        ? "Demo generator · "
                                        : ""}${l.cardCount} cards • ${l.dueCount} due today',
                                leading: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primary.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.menu_book,
                                    color: colorScheme.primary,
                                    size: 22,
                                  ),
                                ),
                                trailing: _buildLessonCardTrailing(
                                  context,
                                  ref,
                                  l,
                                  colorScheme,
                                ),
                                onTap: () {
                                  context.push('/lesson/${l.lessonId}');
                                },
                              );
                            }).toList(),
                          );
                        },
                      );
                    },
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (err, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_off_outlined,
                              size: 48,
                              color: colorScheme.error,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Database connection error: $err',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colorScheme.error),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () {
                                    ref.invalidate(allLessonsProvider);
                                    ref.invalidate(deletedLessonsProvider);
                                    ref.invalidate(schedulerMetricsProvider);
                                  },
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Retry Connection'),
                                ),
                                TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      await ref
                                          .read(appDatabaseProvider)
                                          .clearAllData();
                                      if (!context.mounted) return;
                                      ref.invalidate(appDatabaseProvider);
                                      ref.invalidate(activeProfileProvider);
                                      await ref
                                          .read(seedImporterProvider)
                                          .importSeedLessons();
                                    } on Exception catch (e, st) {
                                      debugPrint(
                                        'Failed to reset and re-load seeds: $e\n$st',
                                      );
                                    }
                                    ref.invalidate(allLessonsProvider);
                                    ref.invalidate(deletedLessonsProvider);
                                    ref.invalidate(schedulerMetricsProvider);
                                  },
                                  icon: const Icon(Icons.restart_alt),
                                  label: const Text(
                                    'Reset & Re-load Seed Lessons',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _bannerPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildLessonCardTrailing(
    BuildContext context,
    WidgetRef ref,
    LessonSummary l,
    ColorScheme colorScheme,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.account_tree_outlined, size: 20),
          tooltip: 'Concept Map',
          onPressed: () => context.push('/concept_map/${l.lessonId}'),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, size: 20),
          tooltip: 'Lesson Options',
          onSelected: (val) {
            if (val == 'study') {
              context.push('/lesson/${l.lessonId}');
            } else if (val == 'edit') {
              context.push('/lesson/${l.lessonId}/edit');
            } else if (val == 'concept_map') {
              context.push('/concept_map/${l.lessonId}');
            } else if (val == 'note_details') {
              _showNoteDetailsSheet(context, ref, l);
            } else if (val == 'delete') {
              _confirmDeleteLesson(context, ref, l.lessonId, l.title);
            }
          },
          itemBuilder: (ctx) => [
            const PopupMenuItem(
              value: 'study',
              child: Row(
                children: [
                  Icon(Icons.play_arrow_outlined, size: 18),
                  SizedBox(width: 10),
                  Text('Study Lesson'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 18),
                  SizedBox(width: 10),
                  Text('Edit Set'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'concept_map',
              child: Row(
                children: [
                  Icon(Icons.account_tree_outlined, size: 18),
                  SizedBox(width: 10),
                  Text('Concept Map'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'note_details',
              child: Row(
                children: [
                  Icon(Icons.description_outlined, size: 18),
                  SizedBox(width: 10),
                  Text('Note Transcript & Details'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colorScheme.error,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Delete Set',
                    style: TextStyle(color: colorScheme.error),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Displays the full original handwritten lecture note transcript, SHA-256 hash, and provenance.
  void _showNoteDetailsSheet(
    BuildContext context,
    WidgetRef ref,
    LessonSummary l,
  ) async {
    final note = await ref.read(noteRepositoryProvider).getNoteById(l.noteId);
    if (!context.mounted) return;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.description_outlined,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Source Note Details',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colorScheme.outline.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.fingerprint, size: 16),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'SHA-256: ${note?.documentHash ?? "Unknown"}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy, size: 16),
                            tooltip: 'Copy Hash',
                            onPressed: () {
                              if (note != null) {
                                Clipboard.setData(
                                  ClipboardData(text: note.documentHash),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Document Hash copied to clipboard',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Note ID: ${l.noteId} • ${l.cardCount} Flashcards Linked',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Original OCR Lecture Transcript:',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: colorScheme.outline.withValues(alpha: 0.3),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        note?.rawOcrText.trim().isNotEmpty == true
                            ? note!.rawOcrText
                            : 'No raw transcript recorded for this note.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          fontFamily: 'monospace',
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.account_tree_outlined),
                        label: const Text('Concept Map'),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          context.push('/concept_map/${l.lessonId}');
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Study Now'),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          context.push('/lesson/${l.lessonId}');
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteLesson(
    BuildContext context,
    WidgetRef ref,
    String lessonId,
    String title,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Flashcard Set?'),
        content: Text(
          'Are you sure you want to delete "$title"?\n\nYou can recover it anytime from Recently Deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(lessonRepositoryProvider).deleteLesson(lessonId);
      ref.invalidate(allLessonsProvider);
      ref.invalidate(deletedLessonsProvider);
      ref.invalidate(schedulerMetricsProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted "$title"'),
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () async {
                await ref
                    .read(lessonRepositoryProvider)
                    .restoreLesson(lessonId);
                ref.invalidate(allLessonsProvider);
                ref.invalidate(deletedLessonsProvider);
                ref.invalidate(schedulerMetricsProvider);
              },
            ),
          ),
        );
      }
    }
  }

  void _showOcrSourceSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final colorScheme = theme.colorScheme;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Add Notes for OCR',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose how you want to add your handwritten notes:',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.camera_alt,
                      color: colorScheme.primary,
                      size: 24,
                    ),
                  ),
                  title: const Text(
                    'Take Photos (Camera)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Capture notes directly with your camera',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    context.push('/capture');
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: colorScheme.secondary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_library,
                      color: colorScheme.secondary,
                      size: 24,
                    ),
                  ),
                  title: const Text(
                    'Choose from Gallery',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Pick note photos from your device gallery',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
                  ),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    try {
                      final picker = ImagePicker();
                      List<XFile> picked = [];
                      try {
                        picked = await picker.pickMultiImage(limit: 5);
                      } on Object catch (_) {
                        final single = await picker.pickImage(
                          source: ImageSource.gallery,
                        );
                        if (single != null) picked = [single];
                      }

                      if (picked.isEmpty) return;

                      final bytesList = <Uint8List>[];
                      for (final file in picked.take(5)) {
                        final b = await file.readAsBytes();
                        bytesList.add(b);
                      }

                      if (context.mounted && bytesList.isNotEmpty) {
                        unawaited(context.push('/capture', extra: bytesList));
                      }
                    } on Object catch (e) {
                      debugPrint('Direct gallery picker error: $e');
                      if (context.mounted) {
                        unawaited(context.push('/capture'));
                      }
                    }
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRecentlyDeletedSheet(
    BuildContext context,
    WidgetRef ref,
    List<LessonSummary> deletedLessons,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final colorScheme = theme.colorScheme;

        return Consumer(
          builder: (context, ref, _) {
            final currentDeleted =
                ref.watch(deletedLessonsProvider).asData?.value ??
                deletedLessons;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.delete_sweep_outlined,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Recently Deleted (${currentDeleted.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        if (currentDeleted.isNotEmpty)
                          TextButton.icon(
                            icon: const Icon(Icons.restore, size: 16),
                            label: const Text('Restore All'),
                            onPressed: () async {
                              for (final l in currentDeleted) {
                                await ref
                                    .read(lessonRepositoryProvider)
                                    .restoreLesson(l.lessonId);
                              }
                              ref.invalidate(allLessonsProvider);
                              ref.invalidate(deletedLessonsProvider);
                              ref.invalidate(schedulerMetricsProvider);
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'All sets restored to library.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Deleted flashcard sets can be recovered back to your study library or permanently deleted.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (currentDeleted.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'Trash is empty.',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: currentDeleted.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final l = currentDeleted[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: colorScheme.error.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.menu_book,
                                  color: colorScheme.error,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                l.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text('${l.cardCount} cards in set'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.restore),
                                    tooltip: 'Restore to Library',
                                    color: colorScheme.primary,
                                    onPressed: () async {
                                      await ref
                                          .read(lessonRepositoryProvider)
                                          .restoreLesson(l.lessonId);
                                      ref.invalidate(allLessonsProvider);
                                      ref.invalidate(deletedLessonsProvider);
                                      ref.invalidate(schedulerMetricsProvider);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Restored "${l.title}"',
                                                ),
                                              ),
                                            );
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_forever),
                                    tooltip: 'Delete Permanently',
                                    color: colorScheme.error,
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (c) => AlertDialog(
                                          title: const Text(
                                            'Delete Permanently?',
                                          ),
                                          content: Text(
                                            'This will permanently delete "${l.title}" and its review progress. This action cannot be undone.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(c).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    colorScheme.error,
                                              ),
                                              onPressed: () =>
                                                  Navigator.of(c).pop(true),
                                              child: const Text(
                                                'Delete Permanently',
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirm == true) {
                                        await ref
                                            .read(lessonRepositoryProvider)
                                            .permanentlyDeleteLesson(
                                              l.lessonId,
                                            );
                                        ref.invalidate(allLessonsProvider);
                                        ref.invalidate(deletedLessonsProvider);
                                        ref.invalidate(
                                          schedulerMetricsProvider,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Quick concept map picker allowing direct exploration from the dashboard.
  void _showConceptMapPicker(BuildContext context, WidgetRef ref) async {
    final lessons = await ref.read(lessonRepositoryProvider).getAllLessons();
    if (!context.mounted) return;
    if (lessons.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No lessons available to display concept maps.'),
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final colorScheme = theme.colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_tree_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Explore Concept Maps',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Select a lesson to explore its interactive visual graph and note grounding:',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: lessons.map((l) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.hub_outlined,
                            color: colorScheme.primary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          l.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${l.cardCount} cards • Interactive graph',
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          context.push('/concept_map/${l.lessonId}');
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDueLessonPicker(
    BuildContext context,
    List<LessonSummary> lessons, {
    bool assistant = false,
  }) {
    final dueLessons = lessons
        .where((lesson) => assistant || lesson.dueCount > 0)
        .toList();
    if (dueLessons.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are no cards due right now.')),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Choose a study set',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                assistant
                    ? 'Choose a lesson to ask questions, listen or practise.'
                    : 'Pick one set to review now. You can stop after this short session.',
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              ...dueLessons.map(
                (lesson) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(lesson.title),
                    subtitle: Text(
                      '${lesson.dueCount} ${lesson.dueCount == 1 ? 'card' : 'cards'} due',
                    ),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      context.push(
                        assistant
                            ? '/study/${lesson.lessonId}'
                            : '/review/${lesson.lessonId}',
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
