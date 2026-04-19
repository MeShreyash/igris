import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class GlowButton extends StatefulWidget {
  const GlowButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 58,
    this.pulse = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool pulse;

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scale = widget.pulse ? 0.96 + (_controller.value * 0.08) : 1.0;
        final glow = 20 + (_controller.value * 18);

        return Transform.scale(
          scale: scale,
          child: GestureDetector(
            onTap: widget.onTap,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.electricViolet, AppTheme.neonPurple],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.neonPurple.withValues(alpha: 0.48),
                    blurRadius: glow,
                    spreadRadius: 1,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 14,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Icon(widget.icon,
                  color: Colors.white, size: widget.size * 0.42),
            ),
          ),
        );
      },
    );
  }
}
