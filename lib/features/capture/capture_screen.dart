// ============================================================================
// NeuroScript AI: Privacy-Preserving Study Platform for Neurodivergent Learners
// File: lib/features/capture/capture_screen.dart
//
// Description:
//   Optical note acquisition screen (FR-01).
//   Enables multi-page burst capture (1 to 5 pages), provides visual framing
//   guide overlays, ambient light metering warnings, flash toggle control,
//   and distinct Camera Scan vs. Gallery Import mode workflows.
//
// Key Concepts:
//   - Multi-Page Burst Acquisition: Buffers up to 5 raw page `Uint8List`
//     captures in memory with thumbnail preview and per-page removal.
//   - Camera Hardware Lifecycle: Initializes `CameraController` safely with
//     permission handling and disposes resources on route exit.
//   - Gallery Import: Supports multi-image import via `ImagePicker` alongside
//     camera capture for real note pages.
// ============================================================================

import 'dart:io';

import 'package:camera/camera.dart';

import 'page_editor.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_palettes.dart';
import '../providers.dart';

enum CaptureSourceMode { camera, gallery }

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key, this.initialPages, this.imagePicker});

  /// Preloaded pages (e.g. imported from gallery on launch).
  final List<Uint8List>? initialPages;

  /// Injected image picker instance for tests or custom picker configurations.
  final ImagePicker? imagePicker;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  String? _cameraUnavailableReason;
  FlashMode _flashMode = FlashMode.off;
  final List<Uint8List> _capturedPages = [];
  bool _isProcessingCapture = false;
  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();
  CaptureSourceMode _selectedMode = CaptureSourceMode.camera;

  @override
  void initState() {
    super.initState();
    if (widget.initialPages != null && widget.initialPages!.isNotEmpty) {
      _capturedPages.addAll(widget.initialPages!.take(5));
    }
    // Non-mobile test hosts do not have the native camera plugin; use the
    // gallery branch if a widget test supplies an image picker.
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      _selectedMode = CaptureSourceMode.gallery;
    }
    if (_capturedPages.isNotEmpty) {
      _selectedMode = CaptureSourceMode.gallery;
    }
    if (_selectedMode == CaptureSourceMode.camera) {
      _initializeCamera();
    }
  }

  void _selectMode(CaptureSourceMode mode) {
    setState(() => _selectedMode = mode);
    if (mode == CaptureSourceMode.camera && _cameraController == null) {
      _initializeCamera();
    }
  }

  bool _initializing = false;

  Future<void> _initializeCamera() async {
    if (_initializing) return;
    _initializing = true;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _cameraUnavailableReason = 'No camera was found.';
          });
        }
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      try {
        await controller.initialize();
      } on Object {
        await controller.dispose();
        rethrow;
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _isCameraInitialized = true;
      });
    } on Object catch (e) {
      debugPrint('Camera initialization fallback: $e');
      if (mounted) {
        setState(
          () => _cameraUnavailableReason =
              'Allow camera access in Settings or choose a gallery photo.',
        );
      }
    } finally {
      _initializing = false;
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_isCameraInitialized) return;
    final nextMode = switch (_flashMode) {
      FlashMode.off => FlashMode.torch,
      FlashMode.torch => FlashMode.auto,
      FlashMode.auto => FlashMode.off,
      _ => FlashMode.off,
    };
    try {
      await _cameraController!.setFlashMode(nextMode);
      if (!mounted) return;
      setState(() => _flashMode = nextMode);
    } on Exception catch (e) {
      debugPrint('Flash toggle error: $e');
    }
  }

  Future<void> _capturePhoto() async {
    if (_isProcessingCapture) return;
    if (_capturedPages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maximum 5 pages allowed per note session.'),
        ),
      );
      return;
    }

    setState(() => _isProcessingCapture = true);

    try {
      Uint8List bytes;
      if (_cameraController != null && _isCameraInitialized) {
        final xFile = await _cameraController!.takePicture();
        try {
          bytes = await xFile.readAsBytes();
        } finally {
          try {
            await File(xFile.path).delete();
          } on FileSystemException {
            debugPrint('Temporary camera file cleanup failed.');
          }
        }
        if (!mounted) return;
      } else {
        throw StateError(
          _cameraUnavailableReason ?? 'Camera is not ready. Try again after checking camera permission.',
        );
      }

      setState(() {
        _capturedPages.add(bytes);
        _isProcessingCapture = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _isProcessingCapture = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not capture this page. Check camera permission and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickImagesFromGallery() async {
    if (_isProcessingCapture) return;
    final remaining = 5 - _capturedPages.length;
    if (remaining <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Maximum 5 pages allowed per note session.'),
          ),
        );
      }
      return;
    }

    setState(() => _isProcessingCapture = true);

    try {
      List<XFile> pickedFiles = [];
      try {
        if (remaining == 1) {
          final file = await _imagePicker.pickImage(
            source: ImageSource.gallery,
          );
          if (file != null) pickedFiles = [file];
        } else {
          pickedFiles = await _imagePicker.pickMultiImage(limit: remaining);
        }
      } on Object catch (e) {
        debugPrint('pickMultiImage fallback: $e');
        final single = await _imagePicker.pickImage(
          source: ImageSource.gallery,
        );
        if (single != null) {
          pickedFiles = [single];
        }
      }

      if (pickedFiles.isEmpty) {
        if (mounted) {
          setState(() => _isProcessingCapture = false);
        }
        return;
      }

      final newBytesList = <Uint8List>[];
      for (final file in pickedFiles.take(remaining)) {
        final bytes = await file.readAsBytes();
        newBytesList.add(bytes);
      }

      if (mounted) {
        setState(() {
          _capturedPages.addAll(newBytesList);
          _isProcessingCapture = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newBytesList.length == 1
                  ? 'Added 1 page from gallery.'
                  : 'Added ${newBytesList.length} pages from gallery.',
            ),
          ),
        );
      }
    } on Object catch (e) {
      debugPrint('Gallery picker error: $e');
      if (mounted) {
        setState(() => _isProcessingCapture = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load gallery images: $e')),
        );
      }
    }
  }

  void _proceedToReview() {
    if (_capturedPages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please capture at least 1 note page first.'),
        ),
      );
      return;
    }

    // Pass captured pages to OCR review screen
    context.push('/ocr-review', extra: _capturedPages);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact =
        MediaQuery.sizeOf(context).width < 450 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final colorScheme = theme.colorScheme;
    final profileAsync = ref.watch(activeProfileProvider);
    final profile = profileAsync.value ?? ProfileType.dyslexia;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        title: const Text('Scan Handwritten Note'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library),
            tooltip: 'Choose from Gallery',
            onPressed: _capturedPages.length < 5
                ? _pickImagesFromGallery
                : null,
          ),

          if (_selectedMode == CaptureSourceMode.camera)
            IconButton(
              icon: Icon(
                _flashMode == FlashMode.torch
                    ? Icons.flash_on
                    : _flashMode == FlashMode.auto
                    ? Icons.flash_auto
                    : Icons.flash_off,
                color: _flashMode != FlashMode.off
                    ? Colors.amber
                    : Colors.white,
              ),
              tooltip: 'Toggle Flash',
              onPressed: _toggleFlash,
            ),
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'Framing Tips',
            onPressed: () => _showFramingTips(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              children: [
                // Mode Selector: Camera Scan vs. Gallery Import
                if (!compact)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: const Color(0xFF16161A),
                    child: Center(
                      child: SegmentedButton<CaptureSourceMode>(
                        style: SegmentedButton.styleFrom(
                          backgroundColor: const Color(0xFF222228),
                          selectedBackgroundColor: colorScheme.primary,
                          selectedForegroundColor: Colors.white,
                          foregroundColor: Colors.white70,
                          side: const BorderSide(color: Colors.white24),
                        ),
                        segments: const [
                          ButtonSegment(
                            value: CaptureSourceMode.camera,
                            icon: Icon(Icons.camera_alt, size: 18),
                            label: Text('Camera Scan'),
                          ),
                          ButtonSegment(
                            value: CaptureSourceMode.gallery,
                            icon: Icon(Icons.photo_library, size: 18),
                            label: Text('Gallery Import'),
                          ),
                        ],
                        selected: {_selectedMode},
                        onSelectionChanged: (set) {
                          _selectMode(set.first);
                        },
                      ),
                    ),
                  ),

                // Mode 1: Camera Scan
                if (_selectedMode == CaptureSourceMode.camera) ...[
                  // Lighting guidance
                  if (!compact)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      color: const Color(0xFF212121),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.light_mode,
                            size: 18,
                            color: Colors.white70,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Use even lighting on a flat page. Tap to focus. Tap a page below to crop or rotate.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Camera Viewfinder & Framing Guide
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_cameraController != null && _isCameraInitialized)
                          Center(
                            child: Builder(
                              builder: (context) => GestureDetector(
                                onTapDown: (event) async {
                                  final box =
                                      context.findRenderObject() as RenderBox;
                                  final pos = event.localPosition;
                                  try {
                                    await _cameraController?.setFocusPoint(
                                      Offset(
                                        (pos.dx / box.size.width).clamp(0, 1),
                                        (pos.dy / box.size.height).clamp(0, 1),
                                      ),
                                    );
                                  } on CameraException {
                                    debugPrint('Focus point unavailable.');
                                  }
                                },
                                child: CameraPreview(_cameraController!),
                              ),
                            ),
                          )
                        else
                          Container(
                            color: const Color(0xFF1E1E24),
                            child: Center(
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.document_scanner,
                                      size: 72,
                                      color: Colors.white54,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Document Framing Viewfinder',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _cameraUnavailableReason ?? 'Align note page inside the borders below',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            side: const BorderSide(
                                              color: Colors.white38,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.photo_library,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Choose from Gallery',
                                          ),
                                          onPressed: _pickImagesFromGallery,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // Framing Guide Corners (Document Bounding Box Overlay)
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 32,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: colorScheme.primary.withValues(
                                    alpha: 0.8,
                                  ),
                                  width: 2.5,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  margin: const EdgeInsets.only(top: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Align page flat within borders',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        if (_isProcessingCapture)
                          Container(
                            color: Colors.black54,
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ] else ...[
                  // Mode 2: Gallery Import Workspace
                  Expanded(
                    child: Container(
                      color: const Color(0xFF141418),
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 20,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E1E26),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: colorScheme.primary.withValues(
                                      alpha: 0.35,
                                    ),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.3,
                                      ),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.photo_library_outlined,
                                      size: 64,
                                      color: colorScheme.primary,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Import Note or Question Paper',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Select up to 5 clear photo captures from your gallery or document files.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: colorScheme.primary,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 24,
                                          vertical: 14,
                                        ),
                                      ),
                                      icon: const Icon(Icons.photo_library),
                                      label: const Text('Choose from Gallery'),
                                      onPressed: _capturedPages.length < 5
                                          ? _pickImagesFromGallery
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                alignment: WrapAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                        color: Colors.white38,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.camera_alt,
                                      size: 16,
                                    ),
                                    label: const Text('+ Scan with Camera'),
                                    onPressed: () {
                                      _selectMode(CaptureSourceMode.camera);
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                // Captured Pages Strip (Burst 1-5 pages)
                Container(
                  height: 100,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  color: const Color(0xFF121214),
                  child: Row(
                    children: [
                      Text(
                        'Pages\n(${_capturedPages.length}/5)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _capturedPages.isEmpty
                            ? const Center(
                                child: Text(
                                  'Flat page • even light',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _capturedPages.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, index) {
                                  return Stack(
                                    children: [
                                      SizedBox(
                                        width: 108,
                                        height: 74,
                                        child: TextButton.icon(
                                          onPressed: () async {
                                            final result =
                                                await Navigator.push<Uint8List>(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) => PageEditor(
                                                      bytes:
                                                          _capturedPages[index],
                                                    ),
                                                  ),
                                                );
                                            if (mounted && result != null) {
                                              setState(
                                                () => _capturedPages[index] =
                                                    result,
                                              );
                                            }
                                          },
                                          icon: Image.memory(
                                            _capturedPages[index],
                                            cacheWidth: 96,
                                            width: 42,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(Icons.description),
                                          ),
                                          label: Text(
                                            'P. ${index + 1}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 0,
                                        right: 0,
                                        child: IconButton(
                                          tooltip: 'Remove page ${index + 1}',
                                          icon: const Icon(Icons.close),
                                          color: Colors.white,
                                          style: IconButton.styleFrom(
                                            backgroundColor:
                                                Colors.red.shade700,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _capturedPages.removeAt(index);
                                            });
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),

                // Keep the preview usable at large text sizes.
                if (compact)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        IconButton.filled(
                          tooltip: 'Choose from Gallery',
                          icon: const Icon(Icons.photo_library),
                          onPressed: _pickImagesFromGallery,
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          tooltip: _selectedMode == CaptureSourceMode.camera
                              ? 'Capture note photo'
                              : 'Switch to camera',
                          icon: const Icon(Icons.camera_alt),
                          onPressed: () {
                            if (_selectedMode == CaptureSourceMode.camera) {
                              _capturePhoto();
                            } else {
                              _selectMode(CaptureSourceMode.camera);
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: _capturedPages.isEmpty
                                ? null
                                : _proceedToReview,
                            child: const Text(
                              'Review OCR',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    color: Colors.black,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Option 2: Gallery Button
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.filledTonal(
                              style: IconButton.styleFrom(
                                backgroundColor:
                                    _selectedMode == CaptureSourceMode.gallery
                                    ? colorScheme.primary
                                    : Colors.white12,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(48, 48),
                              ),
                              icon: const Icon(Icons.photo_library, size: 24),
                              tooltip: 'Choose from Gallery',
                              onPressed: () {
                                if (_selectedMode !=
                                    CaptureSourceMode.gallery) {
                                  _selectMode(CaptureSourceMode.gallery);
                                }
                                if (_capturedPages.length < 5) {
                                  _pickImagesFromGallery();
                                }
                              },
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Gallery',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),

                        // Option 1: Shutter Button (Camera)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              button: true,
                              label: 'Capture note photo',
                              child: GestureDetector(
                                onTap: () {
                                  if (_selectedMode !=
                                      CaptureSourceMode.camera) {
                                    _selectMode(CaptureSourceMode.camera);
                                  } else if (_capturedPages.length < 5) {
                                    _capturePhoto();
                                  }
                                },
                                child: Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3.5,
                                    ),
                                    color: _capturedPages.length < 5
                                        ? colorScheme.primary
                                        : Colors.grey,
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Camera',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),

                        // Proceed to Review Button
                        Flexible(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _capturedPages.isNotEmpty
                                  ? (profile == ProfileType.adhd
                                        ? AppPalettes.adhdSecondary
                                        : colorScheme.primary)
                                  : Colors.grey.shade800,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                            ),
                            onPressed: _capturedPages.isNotEmpty
                                ? _proceedToReview
                                : null,
                            icon: compact
                                ? null
                                : const Icon(Icons.check, size: 18),
                            label: const Text(
                              'Review OCR',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFramingTips(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.lightbulb_outline, color: Colors.amber),
            SizedBox(width: 8),
            Text('Optical Framing Tips'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• Position camera parallel directly above the paper.'),
            SizedBox(height: 6),
            Text('• Ensure entire page fits comfortably within the border.'),
            SizedBox(height: 6),
            Text('• Avoid hand shadows across handwritten lines.'),
            SizedBox(height: 6),
            Text('• You can capture up to 5 consecutive pages per study set.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }
}
