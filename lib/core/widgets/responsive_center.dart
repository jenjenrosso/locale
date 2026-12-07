import 'package:material_ui/material_ui.dart';

/// Büyük ekranlarda (tablet/web) içeriğin aşırı yayılmasını önleyip
/// mobil ergonomisine uygun maksimum genişlikte ortalar.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = 680,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
