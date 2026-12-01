import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Font judul. Pilihan yang cocok: 'Plus Jakarta Sans' (modern, bersih),
/// 'DM Serif Display' (serif elegan, pakai bobot w400), 'Poppins', 'Fraunces'.
const _wordmarkFont = 'Plus Jakarta Sans';
const _wordmarkWeight = FontWeight.w700;

/// Logo NugasSpot: pin lokasi ("spot") berisi buku terbuka ("nugas").
/// Digambar lewat kode, jadi tajam di ukuran apa pun dan tanpa file gambar.
class NugasLogo extends StatelessWidget {
  final double size;

  /// true = untuk latar gelap/tosca: kotak putih, pin tosca, buku putih.
  final bool onDark;
  const NugasLogo({super.key, this.size = 88, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: onDark
            ? _LogoPainter(background: Colors.white, pin: primary, glyph: Colors.white)
            : _LogoPainter(
                background: primary,
                pin: const Color(0xFFF6F7F4),
                glyph: primary,
              ),
      ),
    );
  }
}

/// Tulisan "NugasSpot" dengan gaya yang sama di semua layar.
TextSpan _wordmarkSpan(Color primary, double fontSize) => TextSpan(
      style: GoogleFonts.getFont(
        _wordmarkFont,
        fontSize: fontSize,
        fontWeight: _wordmarkWeight,
        letterSpacing: -0.3,
        color: primary,
      ),
      children: [
        const TextSpan(text: 'Nugas'),
        TextSpan(
          text: 'Spot',
          style: TextStyle(color: primary.withValues(alpha: 0.6)),
        ),
      ],
    );

/// Logo + nama aplikasi, rata tengah (layar login).
class NugasBrand extends StatelessWidget {
  final double logoSize;
  const NugasBrand({super.key, this.logoSize = 88});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        NugasLogo(size: logoSize),
        const SizedBox(height: 16),
        Text.rich(
          _wordmarkSpan(primary, 30),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Logo kecil + nama aplikasi sejajar, untuk judul app bar.
class NugasTitle extends StatelessWidget {
  final double logoSize;

  /// true = dipakai di atas latar tosca (app bar): logo dan tulisan putih.
  final bool onDark;
  const NugasTitle({super.key, this.logoSize = 30, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final color = onDark ? Colors.white : Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NugasLogo(size: logoSize, onDark: onDark),
        const SizedBox(width: 10),
        Text.rich(_wordmarkSpan(color, 22)),
      ],
    );
  }
}

class _LogoPainter extends CustomPainter {
  final Color background;
  final Color pin;
  final Color glyph;
  _LogoPainter({required this.background, required this.pin, required this.glyph});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100); // kanvas kerja 100 x 100

    // Kotak membulat
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(26),
      ),
      Paint()..color = background,
    );

    // Pin lokasi (tetes air)
    final pinPath = Path()
      ..moveTo(50, 80)
      ..cubicTo(42, 70, 28, 58, 28, 44)
      ..arcToPoint(const Offset(72, 44), radius: const Radius.circular(22), clockwise: true)
      ..cubicTo(72, 58, 58, 70, 50, 80)
      ..close();
    canvas.drawPath(pinPath, Paint()..color = pin);

    // Buku terbuka di dalam pin
    final book = Paint()..color = glyph;
    final left = Path()
      ..moveTo(49, 38)
      ..cubicTo(46, 35.5, 40, 34.5, 36, 35.5)
      ..lineTo(36, 50)
      ..cubicTo(40, 49, 46, 50, 49, 53)
      ..close();
    final right = Path()
      ..moveTo(51, 38)
      ..cubicTo(54, 35.5, 60, 34.5, 64, 35.5)
      ..lineTo(64, 50)
      ..cubicTo(60, 49, 54, 50, 51, 53)
      ..close();
    canvas.drawPath(left, book);
    canvas.drawPath(right, book);
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.background != background || old.pin != pin || old.glyph != glyph;
}
