import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../helpers/imagen_helper.dart';

class CarruselTutorialGigante extends StatefulWidget {
  final Color colorPrimario;
  final Color colorSecundario;
  final bool esModoOscuro;
  final Color textColor;
  final Function(bool) onClose;

  const CarruselTutorialGigante({
    super.key,
    required this.colorPrimario,
    required this.colorSecundario,
    required this.esModoOscuro,
    required this.textColor,
    required this.onClose,
  });

  @override
  State<CarruselTutorialGigante> createState() =>
      _CarruselTutorialGiganteState();
}

class _CarruselTutorialGiganteState extends State<CarruselTutorialGigante> {
  final PageController _pageController = PageController();
  int _paginaActual = 0;
  bool _noMostrarDeNuevo = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PageView(
          controller: _pageController,
          onPageChanged: (int page) => setState(() => _paginaActual = page),
          children: [
            _buildSlideCinematico(
              imageUrl:
                  'https://images.unsplash.com/photo-1542838132-92c53300491e?q=80&w=600',
              icono: Icons.waving_hand_rounded,
              titulo: '¡Bienvenido a PROBOJO!',
              subtitulo: 'Tu mercado, a tu propio ritmo.',
              descripcion:
                  'Simulador de precios real, cero sorpresas en caja y un catálogo construido por nuestra comunidad.',
              colorTema: widget.colorSecundario,
            ),
            _buildSlideCinematico(
              imageUrl:
                  'https://images.unsplash.com/photo-1556742049-0cfed4f6a45d?q=80&w=600',
              icono: Icons.add_shopping_cart_rounded,
              titulo: '1. Arma tu Canasta',
              subtitulo: 'Saca cuentas desde tu casa.',
              descripcion:
                  'Toca el botón (+) o ingresa cantidades exactas. Revisa tu total en Bolívares y Dólares al instante.',
              colorTema: widget.colorPrimario,
            ),
            _buildSlideCinematico(
              imageUrl:
                  'https://images.unsplash.com/photo-1583258292688-d0213dc5a3a8?q=80&w=600',
              icono: Icons.event_available_rounded,
              titulo: '2. Reserva tu Mercado',
              subtitulo: 'Nosotros trabajamos por ti.',
              descripcion:
                  'Confirma tu carrito y apartaremos tus productos en horas de poca afluencia. ¡Adiós a las colas eternas!',
              colorTema: widget.colorPrimario,
            ),
            _buildSlideCinematico(
              imageUrl:
                  'https://images.unsplash.com/photo-1616401784845-180882ba9ba8?q=80&w=600',
              icono: Icons.rocket_launch_rounded,
              titulo: 'Próximamente: Delivery',
              subtitulo: 'A la puerta de tu caserío.',
              descripcion:
                  'Por ahora, debes retirar en la sede. Estamos programando el envío satelital rural para futuras versiones.',
              colorTema: Colors.orange.shade400,
            ),
          ],
        ),

        Positioned(
          top: 15,
          right: 15,
          child: InkWell(
            onTap: () => widget.onClose(_noMostrarDeNuevo),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white30, width: 1),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),

        Positioned(
          bottom: 15,
          left: 0,
          right: 0,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  4,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 6,
                    width: _paginaActual == index ? 24 : 6,
                    decoration: BoxDecoration(
                      color: _paginaActual == index
                          ? widget.colorPrimario
                          : Colors.white38,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 15),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 24,
                    width: 24,
                    child: Checkbox(
                      value: _noMostrarDeNuevo,
                      onChanged: (bool? valor) =>
                          setState(() => _noMostrarDeNuevo = valor ?? false),
                      activeColor: widget.colorPrimario,
                      checkColor: Colors.white,
                      side: const BorderSide(color: Colors.white70, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () =>
                        setState(() => _noMostrarDeNuevo = !_noMostrarDeNuevo),
                    child: Text(
                      'No volver a mostrar',
                      style: GoogleFonts.dmSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_paginaActual < 3)
                InkWell(
                  onTap: () {
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: widget.colorPrimario.withValues(alpha: 0.8),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      color: widget.colorPrimario.withValues(alpha: 0.15),
                    ),
                    child: Text(
                      'Siguiente',
                      style: GoogleFonts.dmSans(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                )
              else
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.colorPrimario,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    elevation: 5,
                    shadowColor: widget.colorPrimario.withValues(alpha: 0.4),
                  ),
                  onPressed: () => widget.onClose(_noMostrarDeNuevo),
                  child: Text(
                    '¡Comenzar a Comprar!',
                    style: GoogleFonts.dmSans(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ).animate().fadeIn().scale(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSlideCinematico({
    required String imageUrl,
    required IconData icono,
    required String titulo,
    required String subtitulo,
    required String descripcion,
    required Color colorTema,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: urlImagenOptimizada(imageUrl),
          fit: BoxFit.cover,
          placeholder: (context, url) =>
              Container(color: const Color(0xFF1E293B)),
          errorWidget: (context, url, error) =>
              Container(color: const Color(0xFF1E293B)),
        ),

        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                const Color(0xFF0F172A).withValues(alpha: 0.7),
                const Color(0xFF0F172A).withValues(alpha: 0.95),
                const Color(0xFF0F172A),
              ],
              stops: const [0.0, 0.4, 0.8, 1.0],
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(25, 20, 25, 120),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorTema.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colorTema.withValues(alpha: 0.5),
                    width: 1.5,
                  ),
                ),
                child: Icon(icono, size: 40, color: colorTema),
              ).animate().scale(delay: 200.ms, curve: Curves.easeOutBack),

              const SizedBox(height: 15),

              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  titulo,
                  style: GoogleFonts.philosopher(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ).animate().slideY(begin: 0.1).fadeIn(delay: 300.ms),

              const SizedBox(height: 6),

              Text(
                subtitulo,
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: colorTema,
                ),
                textAlign: TextAlign.center,
              ).animate().slideY(begin: 0.1).fadeIn(delay: 400.ms),

              const SizedBox(height: 12),

              Text(
                descripcion,
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  color: Colors.white.withValues(alpha: 0.85),
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ).animate().slideY(begin: 0.1).fadeIn(delay: 500.ms),
            ],
          ),
        ),
      ],
    );
  }
}
