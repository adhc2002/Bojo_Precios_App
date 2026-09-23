import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalogo_screen.dart';
import 'market_onboarding_screen.dart';

class SedeSelectionScreen extends StatefulWidget {
  final String sedeInicial;
  const SedeSelectionScreen({super.key, this.sedeInicial = ''});

  @override
  State<SedeSelectionScreen> createState() => _SedeSelectionScreenState();
}

class _SedeSelectionScreenState extends State<SedeSelectionScreen>
    with SingleTickerProviderStateMixin {
  static const Color _green = Color(0xFF2E7D32);
  static const Color _greenDark = Color(0xFF1B5E20);
  static const Color _orange = Color(0xFFEF6C00);
  static const Color _orangeDark = Color(0xFFE65100);
  static const Color _ink = Color(0xFF0F172A);
  static const Color _bg = Color(0xFFF2F7F2);

  late String _sedePreferida;
  bool _mostrandoDetalle = false;

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _sedePreferida = widget.sedeInicial;
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _seleccionarSede(String sede) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sede_preferida', sede);

    final onboardingVisto = prefs.getBool('onboarding_visto') ?? false;
    if (!mounted) return;

    if (onboardingVisto) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const CatalogoScreen()),
      );
    } else {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const MarketOnboardingScreen()),
      );
      if (result == true && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const CatalogoScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sedePreferida.isNotEmpty && !_mostrandoDetalle) {
      return _buildVistaRetorno();
    }
    return _buildVistaSeleccion();
  }

  // ===========================================================================
  // VISTA: Retorno rápido (ya tiene sede)
  // ===========================================================================
  Widget _buildVistaRetorno() {
    final esSanare = _sedePreferida == 'sanare';
    final nombreSede = esSanare ? 'SANARÉ' : 'BOJÓ';
    final subtitulo = esSanare ? 'Casco Central' : 'Unión de Productores';
    final Color colorSede = esSanare ? _green : _orange;
    final Color colorSedeDark = esSanare ? _greenDark : _orangeDark;

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 20),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [colorSede, colorSedeDark],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: colorSede.withValues(alpha: 0.3),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.eco_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Bienvenido de vuelta',
                        style: GoogleFonts.dmSans(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        nombreSede,
                        style: GoogleFonts.philosopher(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: _ink,
                          height: 1.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitulo,
                        style: GoogleFonts.dmSans(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                      ),
                      const SizedBox(height: 28),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: _green.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: _green,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    'ABIERTA AHORA',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: _green,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            // Servicios
                            _ServicioRow(
                              icon: Icons.storefront_rounded,
                              texto: esSanare
                                  ? 'Retiro en tienda'
                                  : 'Retiro en sede',
                            ),
                            const SizedBox(height: 10),
                            _ServicioRow(
                              icon: Icons.delivery_dining_rounded,
                              texto: esSanare
                                  ? 'Delivery urbano'
                                  : 'Atención comunitaria',
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colorSede,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shadowColor: colorSede.withValues(alpha: 0.3),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          onPressed: () => _seleccionarSede(_sedePreferida),
                          child: Text(
                            'ENTRAR A $nombreSede',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Cambiar sede
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            setState(() => _mostrandoDetalle = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.swap_horiz_rounded,
                                  color: colorSede, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                'Cambiar de sede',
                                style: GoogleFonts.dmSans(
                                  color: colorSede,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // VISTA: Selección de sede (primera vez o cambio)
  // ===========================================================================
  Widget _buildVistaSeleccion() {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: SlideTransition(
            position: _slideAnim,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 20),
                      // Icono central
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: _green.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Icon(
                          Icons.storefront_rounded,
                          color: _green,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        '¿Dónde harás\ntu mercado?',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.philosopher(
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                          color: _ink,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Elige la sede más cerca de ti\npara retirar tus productos.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 36),

                      // Tarjeta Sanaré
                      _SedeCard(
                        nombre: 'SANARÉ',
                        subtitulo: 'Casco Central',
                        servicios: ['Retiro en tienda', 'Delivery urbano'],
                        colorPrimario: _green,
                        colorSecundario: _greenDark,
                        icon: Icons.location_city_rounded,
                        onTap: () => _seleccionarSede('sanare'),
                      ),
                      const SizedBox(height: 16),

                      // Tarjeta Bojó
                      _SedeCard(
                        nombre: 'BOJÓ',
                        subtitulo: 'Unión de Productores',
                        servicios: ['Retiro en sede', 'Atención comunitaria'],
                        colorPrimario: _orange,
                        colorSecundario: _orangeDark,
                        icon: Icons.landscape_rounded,
                        onTap: () => _seleccionarSede('bojo'),
                      ),

                      const SizedBox(height: 28),

                      // Volver
                      if (_sedePreferida.isNotEmpty)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Navigator.pop(context),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              'Volver',
                              style: GoogleFonts.dmSans(
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// WIDGET: Servicio row
// =============================================================================
class _ServicioRow extends StatelessWidget {
  final IconData icon;
  final String texto;
  const _ServicioRow({required this.icon, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF2E7D32).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: const Color(0xFF2E7D32), size: 18),
        ),
        const SizedBox(width: 12),
        Text(
          texto,
          style: GoogleFonts.dmSans(
            fontSize: 13,
            color: const Color(0xFF0F172A),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// WIDGET: Tarjeta de sede premium
// =============================================================================
class _SedeCard extends StatefulWidget {
  final String nombre;
  final String subtitulo;
  final List<String> servicios;
  final Color colorPrimario;
  final Color colorSecundario;
  final IconData icon;
  final VoidCallback onTap;

  const _SedeCard({
    required this.nombre,
    required this.subtitulo,
    required this.servicios,
    required this.colorPrimario,
    required this.colorSecundario,
    required this.icon,
    required this.onTap,
  });

  @override
  State<_SedeCard> createState() => _SedeCardState();
}

class _SedeCardState extends State<_SedeCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _hoverCtrl;
  late Animation<double> _scaleAnim;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _hoverCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _hoverCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _hoverCtrl.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    setState(() => _isPressed = true);
    _hoverCtrl.forward();
  }

  void _onTapUp(TapUpDetails _) {
    setState(() => _isPressed = false);
    _hoverCtrl.reverse();
  }

  void _onTapCancel() {
    setState(() => _isPressed = false);
    _hoverCtrl.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _scaleAnim,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnim.value,
            child: child,
          );
        },
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: _isPressed
                    ? widget.colorPrimario.withValues(alpha: 0.2)
                    : Colors.black.withValues(alpha: 0.05),
                blurRadius: _isPressed ? 24 : 16,
                offset: Offset(0, _isPressed ? 10 : 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header con gradiente
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [widget.colorPrimario, widget.colorSecundario],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Row(
                  children: [
                    // Icono de sede
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        widget.icon,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.nombre,
                            style: GoogleFonts.philosopher(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitulo,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ],
                ),
              ),

              // Body
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...widget.servicios.map((s) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_outline_rounded,
                                  color: widget.colorPrimario, size: 18),
                              const SizedBox(width: 10),
                              Text(
                                s,
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  color: const Color(0xFF0F172A),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
