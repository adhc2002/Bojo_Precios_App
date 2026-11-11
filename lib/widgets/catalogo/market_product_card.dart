import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../helpers/imagen_helper.dart';
import '../../../models/producto.dart';

class MarketProductCard extends StatelessWidget {
  final Producto producto;
  final String? presentacionActiva;
  final VoidCallback onTapPresentacion;
  final double cantidad;
  final bool esFavorito;
  final Color surface;
  final Color textColor;
  final Color muted;
  final Color primary;
  final Color secondary;
  final bool dark;
  final double tasaDolar;
  final bool alterno;
  final VoidCallback onSumar;
  final VoidCallback onRestar;
  final VoidCallback onTapExacto;
  final VoidCallback onToggleFavorito;

  const MarketProductCard({
    super.key,
    required this.producto,
    this.presentacionActiva,
    required this.onTapPresentacion,
    required this.cantidad,
    required this.esFavorito,
    required this.surface,
    required this.textColor,
    required this.muted,
    required this.primary,
    required this.secondary,
    required this.dark,
    required this.tasaDolar,
    this.alterno = true,
    required this.onSumar,
    required this.onRestar,
    required this.onTapExacto,
    required this.onToggleFavorito,
  });

  @override
  Widget build(BuildContext context) {
    final presentaciones = producto.presentacionesDisponibles;
    final presentacionSeleccionada = producto.presentacionPorCodigo(
      presentacionActiva,
    );
    final imagenSeleccionada =
        presentacionSeleccionada['imageUrl']?.toString().trim() ?? '';
    final imageUrl = imagenSeleccionada.isNotEmpty
        ? imagenSeleccionada
        : producto.imageUrl;
    final bool sinLimite = producto.stockIlimitado;
    final bool agotado = !sinLimite && producto.stockVisible <= 0;
    final stockLabel = sinLimite
        ? 'Disponible'
        : '${formatearCantidad(producto.stockVisible)} ${producto.unidadVenta}';
    final double usd = tasaDolar > 0 ? producto.precio / tasaDolar : 0;
    final cantidadLabel = formatearCantidad(cantidad);
    final bool enCarrito = cantidad > 0;
    final Color colorRibbon = agotado ? const Color(0xFFE53935) : primary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double cardPadding = 8;
        final double imgSize = (constraints.maxWidth - (cardPadding * 2)).clamp(
          1.0,
          double.infinity,
        );

        return Container(
          decoration: BoxDecoration(
            color: surface.withValues(alpha: dark ? 0.78 : 0.96),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: primary.withValues(alpha: dark ? 0.10 : 0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.12 : 0.045),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: imgSize,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: presentaciones.length > 1
                          ? onTapPresentacion
                          : onTapExacto,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(color: primary.withValues(alpha: .06)),
                            CachedNetworkImage(
                              imageUrl: urlImagenOptimizada(
                                imageUrl.isNotEmpty
                                    ? imageUrl
                                    : 'https://images.unsplash.com/photo-1542838132-92c53300491e?q=80&w=500',
                              ),
                              fit: BoxFit.cover,
                              memCacheWidth: 400,
                              maxWidthDiskCache: 800,
                              placeholder: (_, _) => Center(
                                child: Icon(
                                  Icons.eco_outlined,
                                  color: primary.withValues(alpha: .25),
                                  size: imgSize * .22,
                                ),
                              ),
                              errorWidget: (_, _, _) => Center(
                                child: Icon(
                                  Icons.eco_outlined,
                                  color: primary,
                                  size: imgSize * .22,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                height: imgSize * .32,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: .5),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (agotado)
                              Container(
                                color: Colors.black.withValues(alpha: .38),
                              ),
                            Positioned(
                              top: 10,
                              left: -30,
                              child: Transform.rotate(
                                angle: -0.7853981634,
                                child: Container(
                                  width: 108,
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3.5,
                                  ),
                                  color: colorRibbon,
                                  child: Text(
                                    agotado ? 'AGOTADO' : stockLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.dmSans(
                                      color: Colors.white,
                                      fontSize: 6.6,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: .3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onToggleFavorito,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .28),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Icon(
                            esFavorito
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: esFavorito ? secondary : Colors.white,
                            size: 13,
                          ),
                        ),
                      ),
                    ),
                    if (presentaciones.length > 1)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Material(
                          color: Colors.black.withValues(alpha: .58),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onTapPresentacion,
                            child: const Padding(
                              padding: EdgeInsets.all(7),
                              child: Icon(
                                Icons.view_carousel_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 6,
                      bottom: -12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: secondary,
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                              color: secondary.withValues(alpha: .45),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          'Bs ${producto.precio.toStringAsFixed(2)}',
                          style: GoogleFonts.dmSans(
                            color: Colors.white,
                            fontSize: 9.6,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                producto.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  color: textColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 10.4,
                  height: 1.12,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(Icons.attach_money_rounded, size: 10, color: muted),
                  Expanded(
                    child: Text(
                      tasaDolar > 0
                          ? '${usd.toStringAsFixed(2)} · ${producto.unidad}'
                          : producto.unidad,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.dmSans(
                        color: muted,
                        fontSize: 8.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              SizedBox(
                height: 29,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: anim,
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: agotado
                      ? Container(
                          key: const ValueKey('agotado'),
                          decoration: BoxDecoration(
                            color: muted.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'SIN STOCK',
                            style: GoogleFonts.dmSans(
                              color: muted,
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                              letterSpacing: .4,
                            ),
                          ),
                        )
                      : enCarrito
                      ? Container(
                          key: ValueKey('qty_${cantidadLabel}_$cantidad'),
                          decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: primary.withValues(alpha: .35),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              MiniQtyButton(
                                icon: Icons.remove_rounded,
                                onTap: onRestar,
                              ),
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: onTapExacto,
                                  child: Center(
                                    child: Text(
                                      cantidadLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.dmSans(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              MiniQtyButton(
                                icon: Icons.add_rounded,
                                onTap: onSumar,
                              ),
                            ],
                          ),
                        )
                      : GestureDetector(
                          key: const ValueKey('anadir'),
                          behavior: HitTestBehavior.opaque,
                          onTap: onSumar,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: primary, width: 1.4),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 13,
                                  color: primary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'AÑADIR',
                                  style: GoogleFonts.dmSans(
                                    color: primary,
                                    fontSize: 8.4,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: .4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class MiniQtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const MiniQtyButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: SizedBox(
        width: 28,
        height: double.infinity,
        child: Icon(icon, color: Colors.white, size: 15),
      ),
    );
  }
}

class RoundStepperButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const RoundStepperButton({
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
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: 19),
    ),
  );
}
