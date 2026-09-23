import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'catalogo_header_widgets.dart';

class MarketHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Color bgColor;
  final Color surface;
  final Color textColor;
  final Color muted;
  final Color primary;
  final Color secondary;
  final TextEditingController searchCtrl;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onScannerTap;
  final VoidCallback onHelpTap;
  final String sedeActual;
  final VoidCallback onCambiarSede;
  final double tasaDolar;
  final String fechaExcel;
  final int carritoCount;
  final double presupuesto;
  final double gastadoDolares;
  final String tituloSeccion;
  final int totalProductos;
  final List<String> listaEspacios;
  final String espacioActivo;
  final String Function(String) filterLabel;
  final ValueChanged<String> onFilterTap;

  MarketHeaderDelegate({
    required this.bgColor,
    required this.surface,
    required this.textColor,
    required this.muted,
    required this.primary,
    required this.secondary,
    required this.searchCtrl,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onScannerTap,
    required this.onHelpTap,
    required this.sedeActual,
    required this.onCambiarSede,
    required this.tasaDolar,
    required this.fechaExcel,
    required this.carritoCount,
    required this.presupuesto,
    required this.gastadoDolares,
    required this.tituloSeccion,
    required this.totalProductos,
    required this.listaEspacios,
    required this.espacioActivo,
    required this.filterLabel,
    required this.onFilterTap,
  });

  @override
  double get minExtent => 164;

  @override
  double get maxExtent => 164;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final sede = sedeActual == 'sanare' ? 'SANARE' : 'BOJÓ';

    return Container(
      color: bgColor.withValues(alpha: .98),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
      child: Column(
        children: [
          SizedBox(
            height: 32,
            child: Row(
              children: [
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.eco_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onCambiarSede,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MI BOJÓ',
                          style: GoogleFonts.dmSans(
                            color: textColor,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            letterSpacing: 1.2,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              Icons.place_rounded,
                              size: 10,
                              color: secondary,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              'MERCADO $sede',
                              style: GoogleFonts.dmSans(
                                color: muted,
                                fontWeight: FontWeight.w800,
                                fontSize: 7.5,
                                letterSpacing: .7,
                                height: 1,
                              ),
                            ),
                            Icon(
                              Icons.expand_more_rounded,
                              size: 11,
                              color: muted,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'BCV ${tasaDolar > 0 ? tasaDolar.toStringAsFixed(2) : '--'}',
                      style: GoogleFonts.dmSans(
                        color: secondary,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      fechaExcel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.dmSans(color: muted, fontSize: 6.5),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onHelpTap,
                  child: SizedBox(
                    width: 28,
                    height: 30,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: secondary,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: primary.withValues(alpha: .10)),
                    ),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: onSearchChanged,
                      style: GoogleFonts.dmSans(color: textColor, fontSize: 12),
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: primary,
                          size: 18,
                        ),
                        hintText: '¿Qué quieres llevar hoy?',
                        hintStyle: GoogleFonts.dmSans(
                          color: muted,
                          fontSize: 11,
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                        suffixIcon: searchQuery.isEmpty
                            ? null
                            : IconButton(
                                padding: EdgeInsets.zero,
                                onPressed: onClearSearch,
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: muted,
                                  size: 17,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                HeaderAction(
                  icon: CupertinoIcons.barcode_viewfinder,
                  color: secondary,
                  onTap: onScannerTap,
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: HeaderCartBubble(
                    count: carritoCount,
                    primary: primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 34,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: listaEspacios.length + 1,
              itemBuilder: (context, index) {
                if (index == listaEspacios.length) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          backgroundColor: Colors.transparent,
                          isScrollControlled: true,
                          builder: (_) => HeaderWholesaleHint(
                            primary: primary,
                            secondary: secondary,
                            surface: surface,
                            textColor: textColor,
                            muted: muted,
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: secondary.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: secondary.withValues(alpha: .28),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_2_rounded,
                              size: 13,
                              color: secondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'AL MAYOR',
                              style: GoogleFonts.dmSans(
                                color: secondary,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }
                final espacio = listaEspacios[index];
                final activo = espacio == espacioActivo;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onFilterTap(espacio),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: activo ? primary : surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: activo
                              ? primary
                              : primary.withValues(alpha: .10),
                        ),
                      ),
                      child: Text(
                        filterLabel(espacio),
                        style: GoogleFonts.dmSans(
                          color: activo
                              ? Colors.white
                              : textColor.withValues(alpha: .72),
                          fontSize: 9,
                          fontWeight: activo
                              ? FontWeight.w900
                              : FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant MarketHeaderDelegate oldDelegate) =>
      searchQuery != oldDelegate.searchQuery ||
      sedeActual != oldDelegate.sedeActual ||
      carritoCount != oldDelegate.carritoCount ||
      tasaDolar != oldDelegate.tasaDolar ||
      fechaExcel != oldDelegate.fechaExcel ||
      primary != oldDelegate.primary ||
      secondary != oldDelegate.secondary ||
      textColor != oldDelegate.textColor ||
      bgColor != oldDelegate.bgColor ||
      espacioActivo != oldDelegate.espacioActivo ||
      listaEspacios.length != oldDelegate.listaEspacios.length;
}
