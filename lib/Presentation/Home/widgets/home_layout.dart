import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// The Home screen's layout: everything on one screen without scrolling
/// (client request, Dec 2026: users must not have to scroll to find Photo /
/// Video or anything else).
///
/// [top] (header, Call / Alarm / Event) sits at the top and [bottom]
/// (buttons, notices, live location, Photo / Video) at the bottom, both at
/// their natural height. The timer [circle] takes the height in between and
/// shrinks to fit it, so a live-location card or a "scheduled" line makes
/// the circle smaller instead of pushing Photo / Video off the screen.
///
/// Only when even a [minCircleSize] circle doesn't fit (a very small phone,
/// very large text, several notices at once) does the screen scroll, with
/// nothing cut off.
class HomeLayout extends StatelessWidget {
  const HomeLayout({
    super.key,
    required this.top,
    required this.circle,
    required this.bottom,
  });

  /// The smallest the circle gets before the screen scrolls instead
  /// (logical pixels).
  static const double minCircleSize = 150;

  final List<Widget> top;
  final Widget circle;
  final List<Widget> bottom;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: _FitColumn(
            viewportHeight: constraints.hasBoundedHeight
                ? constraints.maxHeight
                : 0,
            minCircleSize: minCircleSize,
            children: [
              Column(mainAxisSize: MainAxisSize.min, children: top),
              FittedBox(fit: BoxFit.scaleDown, child: circle),
              Column(mainAxisSize: MainAxisSize.min, children: bottom),
            ],
          ),
        );
      },
    );
  }
}

/// Exactly three children: top, circle, bottom.
class _FitColumn extends MultiChildRenderObjectWidget {
  const _FitColumn({
    required this.viewportHeight,
    required this.minCircleSize,
    required super.children,
  });

  final double viewportHeight;
  final double minCircleSize;

  @override
  RenderFitColumn createRenderObject(BuildContext context) => RenderFitColumn(
    viewportHeight: viewportHeight,
    minCircleSize: minCircleSize,
  );

  @override
  void updateRenderObject(BuildContext context, RenderFitColumn renderObject) {
    renderObject
      ..viewportHeight = viewportHeight
      ..minCircleSize = minCircleSize;
  }
}

class _FitParentData extends ContainerBoxParentData<RenderBox> {}

/// Lays out top and bottom at their natural height. When the circle can be
/// at least [minCircleSize] tall in the space between, it is given exactly
/// that space and the whole is [viewportHeight] tall (no scrolling);
/// otherwise the circle gets its natural size and the whole is as tall as
/// its children (the scroll view scrolls).
class RenderFitColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FitParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FitParentData> {
  RenderFitColumn({
    required double viewportHeight,
    required double minCircleSize,
  }) : _viewportHeight = viewportHeight, // ignore: prefer_initializing_formals
       _minCircleSize = minCircleSize; // ignore: prefer_initializing_formals

  double _viewportHeight;
  set viewportHeight(double value) {
    if (value == _viewportHeight) return;
    _viewportHeight = value;
    markNeedsLayout();
  }

  double _minCircleSize;
  set minCircleSize(double value) {
    if (value == _minCircleSize) return;
    _minCircleSize = value;
    markNeedsLayout();
  }

  /// Whether the last layout fitted on one screen (for tests).
  bool fitsScreen = true;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FitParentData) {
      child.parentData = _FitParentData();
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final top = firstChild!;
    final circle = childAfter(top)!;
    final bottom = childAfter(circle)!;
    final loose = BoxConstraints(maxWidth: width);

    top.layout(loose, parentUsesSize: true);
    bottom.layout(loose, parentUsesSize: true);
    final space = _viewportHeight - top.size.height - bottom.size.height;

    fitsScreen = space >= _minCircleSize;
    circle.layout(
      fitsScreen
          ? BoxConstraints(maxWidth: width, maxHeight: space)
          : BoxConstraints(maxWidth: width),
      parentUsesSize: true,
    );

    final circleSlot = fitsScreen ? space : circle.size.height;
    final height = fitsScreen
        ? _viewportHeight
        : top.size.height + circleSlot + bottom.size.height;
    size = constraints.constrain(Size(width, math.max(height, 0)));

    (top.parentData! as _FitParentData).offset = Offset(
      (width - top.size.width) / 2,
      0,
    );
    (circle.parentData! as _FitParentData).offset = Offset(
      (width - circle.size.width) / 2,
      top.size.height + (circleSlot - circle.size.height) / 2,
    );
    (bottom.parentData! as _FitParentData).offset = Offset(
      (width - bottom.size.width) / 2,
      size.height - bottom.size.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
