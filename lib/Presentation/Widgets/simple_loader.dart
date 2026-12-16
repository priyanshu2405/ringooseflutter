import 'package:flutter/material.dart';

import '../../Themes/app_color.dart';
import '../../generated/assets.dart';

Widget showSimpleLoaderOverlay() {
  return const ProgressImage(
    cardBgColor: Colors.transparent,
    cardElevation: 0,
    extendSize: 20,
  );
}

/// Shows [child] and, while [isLoading], blocks touches and shows the loader
/// on top of it.
class LoadingOverlay extends StatelessWidget {
  const LoadingOverlay({
    super.key,
    required this.isLoading,
    required this.child,
  });

  final bool isLoading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading) ...[
          const ModalBarrier(dismissible: false, color: Colors.black26),
          showSimpleLoaderOverlay(),
        ],
      ],
    );
  }
}

/// Spinner with the kangaroo logo in the middle; the logo zooms in and out
/// continuously while loading.
class ProgressImage extends StatefulWidget {
  const ProgressImage({
    super.key,
    required this.cardBgColor,
    required this.cardElevation,
    required this.extendSize,
  });

  final Color cardBgColor;
  final double cardElevation;
  final double extendSize;

  @override
  State<ProgressImage> createState() => _ProgressImageState();
}

class _ProgressImageState extends State<ProgressImage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  late final Animation<double> _scale = Tween<double>(
    begin: 0.8,
    end: 1.1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        color: widget.cardBgColor,
        elevation: widget.cardElevation,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8.0)),
        ),
        child: Stack(
          alignment: AlignmentDirectional.center,
          children: [
            Container(
              margin: const EdgeInsets.all(24),
              width: 70 + widget.extendSize,
              height: 70 + widget.extendSize,
              child: CircularProgressIndicator(
                backgroundColor: AppColor.primary.withValues(alpha: 0.1),
                color: AppColor.primary,
              ),
            ),
            ScaleTransition(
              scale: _scale,
              child: Image.asset(
                Assets.icPngKangaroo,
                fit: BoxFit.contain,
                width: 40 + widget.extendSize,
                height: 40 + widget.extendSize,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
