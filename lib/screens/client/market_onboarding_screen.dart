import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MarketOnboardingScreen extends StatefulWidget {
  const MarketOnboardingScreen({super.key});

  @override
  State<MarketOnboardingScreen> createState() =>
      _MarketOnboardingScreenState();
}

class _MarketOnboardingScreenState extends State<MarketOnboardingScreen> {
  static const Color _green = Color(0xFF2E7D32);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _bg = Color(0xFFF2F7F2);

  final PageController _pageCtrl = PageController();
  int _paginaActual = 0;

  final List<_SlideData> _slides = const [
    _SlideData(
      icon: Icons.shopping_bag_rounded,
      iconColor: Color(0xFF2E7D32),
      titulo: 'Compra con claridad',
      descripcion:
          'Arma tu mercado antes de llegar a caja y conoce una estimación de tu compra.',
    ),
    _SlideData(
      icon: Icons.add_circle_outline_rounded,
      iconColor: Color(0xFFEF6C00),
      titulo: 'Añade productos',
      descripcion:
          'Toca + para agregarlos a tu mercado. Puedes ajustar las cantidades en cualquier momento.',
    ),
    _SlideData(
      icon: Icons.check_circle_outline_rounded,
      iconColor: Color(0xFF2E7D32),
      titulo: 'Revisa antes de pagar',
      descripcion:
          'Consulta tu carrito, revisa cantidades y mira el total estimado.',
    ),
  ];

  void _siguiente() {
    if (_paginaActual < _slides.length - 1) {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finalizar();
    }
  }

  Future<void> _finalizar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_visto', true);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, right: 20),
                child: GestureDetector(
                  onTap: _finalizar,
                  child: Text(
                    'Omitir',
                    style: GoogleFonts.dmSans(
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),

            Expanded(
              child: PageView.builder(
                controller: _pageCtrl,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _paginaActual = i),
                itemBuilder: (_, i) => _buildSlide(_slides[i]),
              ),
            ),

            // Dots + Button
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
              child: Column(
                children: [
                  // Dots
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _slides.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _paginaActual == i ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _paginaActual == i
                              ? _green
                              : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _siguiente,
                      child: Text(
                        _paginaActual == _slides.length - 1
                            ? 'COMENZAR MI MERCADO'
                            : 'SIGUIENTE',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlide(_SlideData slide) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icono grande
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: slide.iconColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                slide.icon,
                color: slide.iconColor,
                size: 48,
              ),
            ),
            const SizedBox(height: 36),

            // Título
            Text(
              slide.titulo,
              textAlign: TextAlign.center,
              style: GoogleFonts.philosopher(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: _ink,
              ),
            ),
            const SizedBox(height: 14),

            // Descripción
            Text(
              slide.descripcion,
              textAlign: TextAlign.center,
              style: GoogleFonts.dmSans(
                fontSize: 15,
                color: Colors.grey.shade500,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideData {
  final IconData icon;
  final Color iconColor;
  final String titulo;
  final String descripcion;

  const _SlideData({
    required this.icon,
    required this.iconColor,
    required this.titulo,
    required this.descripcion,
  });
}
