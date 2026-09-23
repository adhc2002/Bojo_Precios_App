import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BudgetCurrencyCard extends StatelessWidget {
  final bool active;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const BudgetCurrencyCard({
    super.key,
    required this.active,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: active ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: active ? color : color.withValues(alpha: .14),
        ),
      ),
      child: Row(
        children: [
          Icon(
            active
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_off_rounded,
            color: active ? Colors.white : color,
            size: 16,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                color: active ? Colors.white : color,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            subtitle,
            style: GoogleFonts.dmSans(
              color: active ? Colors.white70 : color.withValues(alpha: .6),
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    ),
  );
}
