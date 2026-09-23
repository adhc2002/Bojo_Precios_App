import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class MarketEmptyState extends StatelessWidget {
  final Color textColor;
  final Color muted;
  final Color primary;
  final bool searchActive;
  const MarketEmptyState({
    super.key,
    required this.textColor,
    required this.muted,
    required this.primary,
    required this.searchActive,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(30, 80, 30, 120),
    child: Column(
      children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: primary.withValues(alpha: .08),
            shape: BoxShape.circle,
          ),
          child: Icon(
            searchActive ? Icons.search_off_rounded : Icons.storefront_rounded,
            color: primary,
            size: 34,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          searchActive
              ? 'No encontramos ese producto'
              : 'Este espacio está tranquilo',
          style: GoogleFonts.dmSans(
            color: textColor,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          searchActive
              ? 'Prueba con otro nombre o vuelve a Todo.'
              : 'Prueba otra categoría para seguir explorando.',
          textAlign: TextAlign.center,
          style: GoogleFonts.dmSans(color: muted, fontSize: 12, height: 1.35),
        ),
      ],
    ),
  );
}
