import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

typedef PageEdit = ({Uint8List bytes, int turns, Rect crop});

Uint8List editPage(PageEdit edit) {
  final decoded = img.decodeImage(edit.bytes);
  if (decoded == null) throw const FormatException('Unsupported image');
  var image = img.bakeOrientation(decoded);
  if (edit.turns != 0) image = img.copyRotate(image, angle: edit.turns * 90);
  final crop = edit.crop;
  return img.encodeJpg(
    img.copyCrop(
      image,
      x: (image.width * crop.left).floor(),
      y: (image.height * crop.top).floor(),
      width: (image.width * crop.width).round().clamp(1, image.width),
      height: (image.height * crop.height).round().clamp(1, image.height),
    ),
    quality: 95,
  );
}

class PageEditor extends StatefulWidget {
  const PageEditor({super.key, required this.bytes});
  final Uint8List bytes;
  @override
  State<PageEditor> createState() => _PageEditorState();
}

class _PageEditorState extends State<PageEditor> {
  int turns = 0;
  RangeValues horizontal = const RangeValues(0, 1);
  RangeValues vertical = const RangeValues(0, 1);
  bool saving = false;
  Rect get crop => Rect.fromLTRB(
    horizontal.start,
    vertical.start,
    horizontal.end,
    vertical.end,
  );

  Future<void> apply() async {
    setState(() => saving = true);
    try {
      final result = await compute(editPage, (
        bytes: widget.bytes,
        turns: turns,
        crop: crop,
      ));
      if (mounted) Navigator.pop(context, result);
    } on Object {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not edit this photo. Try another image.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Edit page'),
      actions: [
        IconButton(
          tooltip: 'Rotate right',
          icon: const Icon(Icons.rotate_right),
          onPressed: saving
              ? null
              : () => setState(() {
                  turns = (turns + 1) % 4;
                  final old = horizontal;
                  horizontal = RangeValues(
                    1 - vertical.end,
                    1 - vertical.start,
                  );
                  vertical = old;
                }),
        ),
        TextButton(onPressed: saving ? null : apply, child: const Text('Done')),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: FittedBox(
                child: Stack(
                  children: [
                    RotatedBox(
                      quarterTurns: turns,
                      child: Image.memory(widget.bytes, cacheWidth: 1200),
                    ),
                    Positioned.fill(
                      child: CustomPaint(painter: _CropMask(crop)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (saving) const LinearProgressIndicator(),
          for (final isWidth in [true, false])
            Row(
              children: [
                const SizedBox(width: 16),
                Text(isWidth ? 'Sides' : 'Top / bottom'),
                Expanded(
                  child: RangeSlider(
                    values: isWidth ? horizontal : vertical,
                    semanticFormatterCallback: (n) => '${(n * 100).round()}%',
                    onChanged: saving
                        ? null
                        : (v) {
                            if (v.end - v.start >= 0.1) {
                              setState(() {
                                if (isWidth) {
                                  horizontal = v;
                                } else {
                                  vertical = v;
                                }
                              });
                            }
                          },
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

class _CropMask extends CustomPainter {
  const _CropMask(this.crop);
  final Rect crop;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(rect),
      Paint()..color = Colors.black54,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_CropMask oldDelegate) => oldDelegate.crop != crop;
}
