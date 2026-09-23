import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HeaderAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const HeaderAction({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      width: 45,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .15)),
      ),
      child: Icon(icon, color: color, size: 21),
    ),
  );
}

class HeaderCartBubble extends StatelessWidget {
  final int count;
  final Color primary;
  const HeaderCartBubble({super.key, required this.count, required this.primary});
  @override
  Widget build(BuildContext context) => Container(
    width: 45,
    height: 48,
    decoration: BoxDecoration(
      color: primary,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        const Icon(
          Icons.shopping_basket_rounded,
          color: Colors.white,
          size: 20,
        ),
        if (count > 0)
          Positioned(
            top: 5,
            right: 5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.dmSans(
                  color: primary,
                  fontWeight: FontWeight.w900,
                  fontSize: 8,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class HeaderWholesaleHint extends StatelessWidget {
  final Color primary;
  final Color secondary;
  final Color surface;
  final Color textColor;
  final Color muted;
  const HeaderWholesaleHint({
    super.key,
    required this.primary,
    required this.secondary,
    required this.surface,
    required this.textColor,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: muted.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.inventory_2_rounded,
                  color: secondary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Compra al mayor',
                style: GoogleFonts.dmSans(
                  color: textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Busca un producto con presentación por bulto y elige cuántos paquetes quieres agregar.',
            style: GoogleFonts.dmSans(
              color: muted,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Icon(Icons.touch_app_rounded, color: primary, size: 16),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'También puedes tocar cualquier producto con opciones de bulto para ver sus presentaciones.',
                    style: GoogleFonts.dmSans(
                      color: textColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  'ENTENDIDO',
                  style: GoogleFonts.dmSans(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
