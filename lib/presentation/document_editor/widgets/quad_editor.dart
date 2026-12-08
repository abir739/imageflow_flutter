import 'dart:io';

import 'package:flutter/material.dart';

import '../../../domain/entities/quad.dart';

const _accent = Color(0xFFEC4899);

/// Shows the photo with the page outline and four draggable corner handles.
/// While a corner is dragged, a magnifier above the finger shows it up close.
class QuadEditor extends StatefulWidget {
  const QuadEditor({
    super.key,
    required this.imagePath,
    required this.imageWidth,
    required this.imageHeight,
    required this.quad,
    required this.onCornerMoved,
  });

  final String imagePath;
  final int imageWidth;
  final int imageHeight;
  final Quad quad;
  final void Function(int index, PixelPoint point) onCornerMoved;

  @override
  State<QuadEditor> createState() => _QuadEditorState();
}

class _QuadEditorState extends State<QuadEditor> {
  /// How close (logical pixels) a touch must be to grab a corner.
  static const _grabRadius = 48.0;
  static const _magnifierSize = 110.0;
  static const _magnifierLift = 90.0;

  int? _activeCorner;

  /// Finger position minus corner position, so the corner doesn't jump.
  Offset _grabOffset = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final box = Offset.zero & constraints.biggest;
        final imageSize = Size(
          widget.imageWidth.toDouble(),
          widget.imageHeight.toDouble(),
        );
        final fitted = applyBoxFit(BoxFit.contain, imageSize, box.size);
        final dest = Alignment.center.inscribe(fitted.destination, box);
        final scale = dest.width / imageSize.width;

        Offset toScreen(PixelPoint p) =>
            dest.topLeft + Offset(p.x * scale, p.y * scale);
        PixelPoint toImage(Offset o) =>
            PixelPoint((o.dx - dest.left) / scale, (o.dy - dest.top) / scale);

        final points = widget.quad.corners.map(toScreen).toList();
        final active = _activeCorner;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _grab(d.localPosition, points),
          onPanUpdate: (d) {
            if (_activeCorner == null) return;
            widget.onCornerMoved(
              _activeCorner!,
              toImage(d.localPosition - _grabOffset),
            );
          },
          onPanEnd: (_) => setState(() => _activeCorner = null),
          onPanCancel: () => setState(() => _activeCorner = null),
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: dest,
                child: Image.file(
                  File(widget.imagePath),
                  fit: BoxFit.fill,
                  cacheWidth:
                      (dest.width * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _QuadPainter(
                    points: points,
                    imageRect: dest,
                    activeCorner: active,
                  ),
                ),
              ),
              if (active != null) _magnifier(points[active], box),
            ],
          ),
        );
      },
    );
  }

  void _grab(Offset touch, List<Offset> points) {
    int? nearest;
    var best = _grabRadius;
    for (var i = 0; i < points.length; i++) {
      final d = (points[i] - touch).distance;
      if (d < best) {
        best = d;
        nearest = i;
      }
    }
    setState(() {
      _activeCorner = nearest;
      if (nearest != null) _grabOffset = touch - points[nearest];
    });
  }

  /// Magnifier above the corner (below it near the top edge), magnifying the
  /// corner itself rather than the finger.
  Widget _magnifier(Offset corner, Rect box) {
    const half = _magnifierSize / 2;
    final above = corner.dy - _magnifierLift - half >= box.top;
    final lift = above ? _magnifierLift : -_magnifierLift;
    final left = (corner.dx - half).clamp(box.left, box.right - _magnifierSize);
    final top = corner.dy - lift - half;
    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        child: RawMagnifier(
          size: const Size.square(_magnifierSize),
          magnificationScale: 2.5,
          // From the magnifier's center to the corner it shows.
          focalPointOffset: corner - Offset(left + half, top + half),
          decoration: const MagnifierDecoration(
            shape: CircleBorder(side: BorderSide(color: _accent, width: 3)),
          ),
        ),
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter({
    required this.points,
    required this.imageRect,
    required this.activeCorner,
  });

  final List<Offset> points;
  final Rect imageRect;
  final int? activeCorner;

  @override
  void paint(Canvas canvas, Size size) {
    // Dim everything outside the page.
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(imageRect)
      ..addPolygon(points, true);
    canvas.drawPath(outside, Paint()..color = Colors.black54);

    canvas.drawPath(
      Path()..addPolygon(points, true),
      Paint()
        ..color = _accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    for (var i = 0; i < points.length; i++) {
      final r = i == activeCorner ? 14.0 : 11.0;
      canvas.drawCircle(points[i], r, Paint()..color = Colors.white);
      canvas.drawCircle(
        points[i],
        r,
        Paint()
          ..color = _accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_QuadPainter old) =>
      old.activeCorner != activeCorner ||
      old.imageRect != imageRect ||
      !_samePoints(old.points, points);

  static bool _samePoints(List<Offset> a, List<Offset> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return a.length == b.length;
  }
}
