import 'package:flutter/material.dart';

/// Layered radial fields blend violet, blue and teal without hard bands.
class FundMesh extends StatelessWidget {
  const FundMesh({super.key, required this.child, this.treasury = false});
  final Widget child;
  final bool treasury;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color:
                treasury ? const Color(0xFF082A25) : const Color(0xFF11152B)),
        child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: RadialGradient(
                  center: Alignment(-1, -.9),
                  radius: 1.5,
                  colors: treasury
                      ? const [Color(0xFF167D5C), Color(0x00167D5C)]
                      : const [Color(0xFF714CAE), Color(0x00714CAE)])),
          child: DecoratedBox(
            decoration: BoxDecoration(
                gradient: RadialGradient(
                    center: Alignment(1, .8),
                    radius: 1.4,
                    colors: treasury
                        ? const [Color(0xFF174E43), Color(0x00174E43)]
                        : const [Color(0xFF176878), Color(0x00176878)])),
            child: DecoratedBox(
              decoration: BoxDecoration(
                  gradient: RadialGradient(
                      center: Alignment(.7, -1),
                      radius: 1.1,
                      colors: treasury
                          ? const [Color(0x8873B886), Color(0x0073B886)]
                          : const [Color(0x884963AB), Color(0x004963AB)])),
              child: child,
            ),
          ),
        ),
      );
}
