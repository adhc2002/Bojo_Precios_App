import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MarketStatusBar extends StatelessWidget {
  final Color primary;
  final Color secondary;
  final Color surface;
  final Color textColor;
  final Color muted;
  final bool dark;
  final int items;
  final double spent;
  final double budget;
  final VoidCallback onOpenCart;
  const MarketStatusBar({
    super.key,
    required this.primary,
    required this.secondary,
    required this.surface,
    required this.textColor,
    required this.muted,
    required this.dark,
    required this.items,
    required this.spent,
    required this.budget,
    required this.onOpenCart,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = budget > 0
        ? (budget - spent).clamp(0, double.infinity)
        : 0.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpenCart,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: surface.withValues(alpha: .96),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primary.withValues(alpha: .14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? .2 : .08),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 37,
                height: 37,
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shopping_basket_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      items == 0
                          ? 'Tu canasta está esperando'
                          : '$items ${items == 1 ? 'producto' : 'productos'} en tu canasta',
                      style: GoogleFonts.dmSans(
                        color: textColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      budget > 0
                          ? 'Disponible: \$${remaining.toStringAsFixed(2)}'
                          : 'Toca para revisar tu compra',
                      style: GoogleFonts.dmSans(color: muted, fontSize: 8),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: secondary, size: 19),
            ],
          ),
        ),
      ),
    );
  }
}
