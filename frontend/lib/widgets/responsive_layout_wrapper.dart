import 'package:flutter/material.dart';

class ResponsiveLayoutWrapper extends StatelessWidget {
  const ResponsiveLayoutWrapper({
    super.key,
    required this.mobile,
    required this.desktopPrimary,
    this.desktopSecondary,
  });

  final Widget mobile;
  final Widget desktopPrimary;
  final Widget? desktopSecondary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 980 || desktopSecondary == null) {
          return mobile;
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: desktopPrimary),
            const SizedBox(width: 22),
            Expanded(flex: 4, child: desktopSecondary!),
          ],
        );
      },
    );
  }
}
