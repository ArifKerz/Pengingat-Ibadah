import 'package:flutter/material.dart';

import '../../app/theme.dart';

class PageIntro extends StatelessWidget {
  const PageIntro(
    this.eyebrow,
    this.title,
    this.subtitle, {
    super.key,
    this.action,
  });
  final String eyebrow, title, subtitle;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 26),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                eyebrow.toUpperCase(),
                style: TextStyle(
                  color: context.primary,
                  fontSize: 11,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ?action,
          ],
        ),
        const SizedBox(height: 10),
        Text(title, style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 8),
        Text(subtitle, style: TextStyle(color: context.muted, height: 1.55)),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        ?action,
      ],
    ),
  );
}

class InfoPanel extends StatelessWidget {
  const InfoPanel(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.action,
  });
  final String text;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.primary.withValues(alpha: .065),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: context.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: context.muted,
                ),
              ),
            ),
          ],
        ),
        if (action != null)
          Padding(padding: const EdgeInsets.only(top: 10), child: action),
      ],
    ),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.event_note_outlined,
    this.action,
  });
  final String title, message;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: .08),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: context.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted),
          ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 18), child: action),
        ],
      ),
    ),
  );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class MosqueArt extends StatelessWidget {
  const MosqueArt({super.key, this.color = const Color(0xFFB5CDA6)});
  final Color color;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _MosquePainter(color));
}

class _MosquePainter extends CustomPainter {
  _MosquePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: .35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final w = size.width, h = size.height;
    final arch = Path()
      ..moveTo(w * .1, h)
      ..lineTo(w * .1, h * .55)
      ..cubicTo(w * .1, h * .25, w * .38, h * .2, w * .5, h * .04)
      ..cubicTo(w * .62, h * .2, w * .9, h * .25, w * .9, h * .55)
      ..lineTo(w * .9, h);
    canvas.drawPath(arch, paint);
    canvas.save();
    canvas.translate(w * .12, h * .14);
    canvas.scale(.76, .88);
    canvas.drawPath(arch, paint);
    canvas.restore();
    for (var i = 0; i < 3; i++) {
      final x = w * (.31 + i * .19);
      canvas.drawLine(Offset(x, h * .8), Offset(x, h), paint);
    }
    canvas.drawCircle(Offset(w * .5, h * .46), w * .065, paint);
  }

  @override
  bool shouldRepaint(covariant _MosquePainter oldDelegate) =>
      oldDelegate.color != color;
}
