import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../Themes/app_color.dart';
import '../tour_content.dart';

/// Renders one [TourBlock] in white text on the red tour background.
class TourBlockView extends StatelessWidget {
  const TourBlockView({super.key, required this.block});

  final TourBlock block;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyMedium?.copyWith(
      color: AppColor.white,
      fontSize: 14,
      height: 1.45,
    );
    final heading = textTheme.titleMedium?.copyWith(
      color: AppColor.white,
      fontSize: 17,
      fontWeight: FontWeight.w600,
      height: 1.35,
    );

    switch (block.type) {
      case TourBlockType.paragraph:
        return _spaced(_text(body));
      case TourBlockType.centeredParagraph:
        return _spaced(_text(body, align: TextAlign.center));
      case TourBlockType.heading:
        return Padding(
          padding: EdgeInsets.only(top: 1.5.h, bottom: 0.6.h),
          child: Text(block.text, style: heading),
        );
      case TourBlockType.centeredHeading:
        return Padding(
          padding: EdgeInsets.only(top: 2.h, bottom: 0.6.h),
          child: Text(block.text, style: heading, textAlign: TextAlign.center),
        );
      case TourBlockType.check:
        return _spaced(
          _Marked(
            marker: Icon(Icons.check, color: AppColor.white, size: 5.w),
            markerWidth: 7.w,
            child: _text(body),
          ),
        );
      case TourBlockType.bullet:
        return _Marked(
          marker: Text('•', style: body),
          markerWidth: 4.w,
          indent: 2.w,
          child: _text(body),
        );
      case TourBlockType.nestedBullet:
        // Dot lines up under the text of the item above it.
        return _Marked(
          marker: Text('•', style: body),
          markerWidth: 4.w,
          indent: 9.w,
          child: _text(body),
        );
    }
  }

  /// The block's text, with its optional [TourBlock.lead] in bold first.
  Widget _text(TextStyle? style, {TextAlign align = TextAlign.start}) {
    final lead = block.lead;
    return Text.rich(
      TextSpan(
        children: [
          if (lead != null)
            TextSpan(
              text: lead,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          TextSpan(text: block.text),
        ],
      ),
      style: style,
      textAlign: align,
    );
  }

  Widget _spaced(Widget child) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 0.6.h),
      child: child,
    );
  }
}

/// A marker (check or bullet) followed by wrapping content.
class _Marked extends StatelessWidget {
  const _Marked({
    required this.marker,
    required this.markerWidth,
    required this.child,
    this.indent = 0,
  });

  final Widget marker;
  final double markerWidth;
  final Widget child;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: markerWidth, child: marker),
          Expanded(child: child),
        ],
      ),
    );
  }
}
