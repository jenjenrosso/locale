import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Uygulama açılışında tüm ekranı bordo zemin ve `locale` logosuyla kaplayan
/// açılış ekranı. Arka planda veriler yüklenirken ~1.8 sn görünür, ardından
/// yumuşak bir geçişle kapanır.
class BrandSplashOverlay extends StatefulWidget {
  const BrandSplashOverlay({
    super.key,
    required this.child,
    this.displayDuration = const Duration(milliseconds: 1800),
  });

  final Widget child;
  final Duration displayDuration;

  @override
  State<BrandSplashOverlay> createState() => _BrandSplashOverlayState();
}

class _BrandSplashOverlayState extends State<BrandSplashOverlay> {
  bool _visible = true;
  bool _removed = false;
  Timer? _holdTimer;
  Timer? _removeTimer;

  @override
  void initState() {
    super.initState();
    _holdTimer = Timer(widget.displayDuration, () {
      if (!mounted) return;
      setState(() => _visible = false);
      _removeTimer = Timer(const Duration(milliseconds: 380), () {
        if (mounted) setState(() => _removed = true);
      });
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _removeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_removed) return widget.child;

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            ignoring: !_visible,
            child: AnimatedOpacity(
              opacity: _visible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light.copyWith(
                  statusBarColor: AppTheme.brandCrimson,
                  systemNavigationBarColor: AppTheme.brandCrimson,
                ),
                child: ColoredBox(
                  color: AppTheme.brandCrimson,
                  child: Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.92, end: 1.0),
                      duration: const Duration(milliseconds: 550),
                      curve: Curves.easeOutCubic,
                      builder: (context, scale, child) => Transform.scale(
                        scale: scale,
                        child: child,
                      ),
                      child: Image.asset(
                        'assets/icon/locale_logo.png',
                        width: 220,
                        height: 220,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
