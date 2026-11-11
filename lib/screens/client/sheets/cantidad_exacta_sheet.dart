import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../helpers/imagen_helper.dart';
import '../../../models/producto.dart';
import '../../../widgets/catalogo/market_product_card.dart';

Color _widgetColorMuted(bool dark) =>
    dark ? Colors.white54 : const Color(0xFF727970);

Future<void> mostrarCantidadExactaSheet({
  required BuildContext context,
  required Producto p,
  required bool esModoOscuro,
  required Color colorPrimario,
  required Color colorSecundario,
  required double tasaDolar,
  String? cartKey,
  required void Function(String id, double cantidad) onCarritoChanged,
}) async {
  final itemKey = cartKey ?? p.id;
  final double paso = p.pasoEfectivo;
  double cantidadTemp = MemoriaApp.carrito[itemKey] ?? paso;
  double? factorActivo;
  int bultosSeleccionados = 0;

  if (p.unidadesAlternas.isNotEmpty &&
      cantidadTemp >= p.unidadesAlternas.first['factor']) {
    for (final ua in p.unidadesAlternas) {
      final double factor = (ua['factor'] as num).toDouble();
      if (cantidadTemp > 0 && cantidadTemp % factor == 0) {
        factorActivo = factor;
        bultosSeleccionados = (cantidadTemp / factor).toInt();
        break;
      }
    }
  }

  final TextEditingController cantidadCtrl = TextEditingController(
    text: formatearCantidad(cantidadTemp),
  );

  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 10,
              right: 10,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 10,
            ),
            child: StatefulBuilder(
              builder: (context, setModalState) {
                final double totalParcial = p.precio * cantidadTemp;
                final String? stockTexto = p.stockIlimitado
                    ? null
                    : formatearCantidad(p.stockVisible);

                void cambiarCantidad(double nuevaCantidad) {
                  if (p.stockIlimitado) {
                    if (nuevaCantidad.isNaN || nuevaCantidad < 0) {
                      nuevaCantidad = 0;
                    }
                    nuevaCantidad = redondearCantidad(nuevaCantidad);
                  } else {
                    if (nuevaCantidad.isNaN || nuevaCantidad < 0) {
                      nuevaCantidad = 0;
                    }
                    nuevaCantidad = redondearCantidad(
                      nuevaCantidad.clamp(0.0, p.stockVisible).toDouble(),
                    );
                  }
                  setModalState(() {
                    cantidadTemp = nuevaCantidad;
                    final nuevoTexto = formatearCantidad(cantidadTemp);
                    cantidadCtrl.value = TextEditingValue(
                      text: nuevoTexto,
                      selection: TextSelection.collapsed(
                        offset: nuevoTexto.length,
                      ),
                    );
                  });
                }

                double _leerCantidadDelCampo() {
                  final crudo = cantidadCtrl.text.trim().replaceAll(',', '.');
                  final parseado = double.tryParse(crudo);
                  if (parseado == null || parseado.isNaN) return cantidadTemp;
                  if (parseado < 0) return 0;
                  if (p.stockIlimitado) return redondearCantidad(parseado);
                  return redondearCantidad(
                    parseado.clamp(0.0, p.stockVisible).toDouble(),
                  );
                }

                void seleccionarBulto(double factor) {
                  if (factorActivo == factor) {
                    bultosSeleccionados++;
                  } else {
                    factorActivo = factor;
                    bultosSeleccionados = 1;
                  }
                  cambiarCantidad(factorActivo! * bultosSeleccionados);
                }

                void ajustarBultos(int delta) {
                  bultosSeleccionados = (bultosSeleccionados + delta).clamp(
                    0,
                    999,
                  );
                  if (bultosSeleccionados == 0) {
                    factorActivo = null;
                    cambiarCantidad(paso);
                  } else {
                    cambiarCantidad(factorActivo! * bultosSeleccionados);
                  }
                }

                final double precioUsdUnitario = tasaDolar > 0
                    ? p.precio / tasaDolar
                    : 0;
                final double totalUsd = tasaDolar > 0
                    ? totalParcial / tasaDolar
                    : 0;

                return Container(
                  constraints: BoxConstraints(
                    maxWidth: 520,
                    maxHeight: MediaQuery.of(context).size.height * 0.68,
                  ),
                  decoration: BoxDecoration(
                    color: esModoOscuro
                        ? const Color(0xFF111A14)
                        : const Color(0xFFFFFEF9),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: colorPrimario.withValues(alpha: 0.15),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 30,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 9),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colorPrimario.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.shopping_basket_rounded,
                                color: colorPrimario,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'TU CANASTA',
                                    style: GoogleFonts.dmSans(
                                      color: colorPrimario,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    p.nombre,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.dmSans(
                                      color: Colors.black87,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      height: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.of(sheetContext).pop(),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color:
                                      (esModoOscuro
                                              ? Colors.white
                                              : Colors.black)
                                          .withValues(alpha: 0.06),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: Colors.black87,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: esModoOscuro
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.06),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(19),
                                  border: Border.all(
                                    color: colorPrimario.withValues(
                                      alpha: 0.08,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: SizedBox(
                                        width: 74,
                                        height: 74,
                                        child: p.imageUrl.isNotEmpty
                                            ? CachedNetworkImage(
                                                imageUrl: urlImagenOptimizada(p.imageUrl),
                                                fit: BoxFit.cover,
                                                placeholder: (_, _) =>
                                                    Container(
                                                      color: colorPrimario
                                                          .withValues(
                                                            alpha: 0.05,
                                                          ),
                                                      child: Icon(
                                                        Icons.image_outlined,
                                                        color: colorPrimario,
                                                        size: 22,
                                                      ),
                                                    ),
                                                errorWidget: (_, _, _) =>
                                                    Container(
                                                      color: colorPrimario
                                                          .withValues(
                                                            alpha: 0.06,
                                                          ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: Icon(
                                                        Icons.eco_outlined,
                                                        color: colorPrimario,
                                                        size: 24,
                                                      ),
                                                    ),
                                              )
                                            : Container(
                                                color: colorPrimario.withValues(
                                                  alpha: 0.06,
                                                ),
                                                alignment: Alignment.center,
                                                child: Icon(
                                                  Icons.eco_outlined,
                                                  color: colorPrimario,
                                                  size: 24,
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Bs. ${p.precio.toStringAsFixed(2)} / ${p.unidad}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.dmSans(
                                              color: colorSecundario,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              height: 1,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: colorPrimario
                                                      .withValues(alpha: 0.10),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  'USD',
                                                  style: GoogleFonts.dmSans(
                                                    color: colorPrimario,
                                                    fontSize: 7,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Expanded(
                                                child: Text(
                                                  tasaDolar > 0
                                                      ? '\$${precioUsdUnitario.toStringAsFixed(2)} / ${p.unidad}'
                                                      : 'No disponible',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: GoogleFonts.dmSans(
                                                    color: colorPrimario,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w900,
                                                    height: 1,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 7),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.inventory_2_outlined,
                                                size: 13,
                                                color: colorPrimario,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  stockTexto == null
                                                      ? 'Disponible'
                                                      : '$stockTexto ${p.unidadVenta} disponibles',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: GoogleFonts.dmSans(
                                                    color: Colors.black87,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              Center(
                                child: Text(
                                  p.seVendePorPeso || p.esPorGramos
                                      ? '¿CUÁNTA CANTIDAD QUIERES LLEVAR?'
                                      : '¿CUÁNTAS UNIDADES QUIERES LLEVAR?',
                                  style: GoogleFonts.dmSans(
                                    color: _widgetColorMuted(esModoOscuro),
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 7),
                              Container(
                                height: 60,
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: colorPrimario.withValues(alpha: 0.055),
                                  borderRadius: BorderRadius.circular(21),
                                ),
                                child: Row(
                                  children: [
                                    RoundStepperButton(
                                      icon: Icons.remove_rounded,
                                      color: colorPrimario,
                                      onTap: () =>
                                          cambiarCantidad(cantidadTemp - paso),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: cantidadCtrl,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.dmSans(
                                          color: Colors.black87,
                                          fontSize: 27,
                                          fontWeight: FontWeight.w900,
                                        ),
                                        decoration: InputDecoration(
                                          border: InputBorder.none,
                                          isDense: true,
                                          hintText: p.seVendePorPeso || paso < 1
                                              ? '0.0'
                                              : '0',
                                          hintStyle: GoogleFonts.dmSans(
                                            color: _widgetColorMuted(
                                              esModoOscuro,
                                            ).withValues(alpha: 0.30),
                                            fontSize: 27,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          suffixText: p.unidadVenta
                                              .toLowerCase(),
                                          suffixStyle: GoogleFonts.dmSans(
                                            color: _widgetColorMuted(
                                              esModoOscuro,
                                            ),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        onChanged: (value) {
                                          final crudo = value.trim().replaceAll(
                                            ',',
                                            '.',
                                          );
                                          if (crudo.isEmpty) {
                                            setModalState(
                                              () => cantidadTemp = 0,
                                            );
                                            return;
                                          }
                                          final double? valor = double.tryParse(
                                            crudo,
                                          );
                                          if (valor == null || valor.isNaN) {
                                            return;
                                          }
                                          // No reescribir el TextField mientras
                                          // escribe (rompe decimales 1.5 / 0.25).
                                          double siguiente = valor < 0
                                              ? 0
                                              : valor;
                                          if (!p.stockIlimitado &&
                                              siguiente > p.stockVisible) {
                                            siguiente = p.stockVisible;
                                          }
                                          setModalState(
                                            () => cantidadTemp =
                                                redondearCantidad(siguiente),
                                          );
                                        },
                                        onSubmitted: (_) {
                                          cambiarCantidad(
                                            _leerCantidadDelCampo(),
                                          );
                                        },
                                        onEditingComplete: () {
                                          cambiarCantidad(
                                            _leerCantidadDelCampo(),
                                          );
                                        },
                                      ),
                                    ),
                                    RoundStepperButton(
                                      icon: Icons.add_rounded,
                                      color: colorPrimario,
                                      onTap: () =>
                                          cambiarCantidad(cantidadTemp + paso),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 9),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colorSecundario.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'ESTA SELECCIÓN',
                                            style: GoogleFonts.dmSans(
                                              color: _widgetColorMuted(
                                                esModoOscuro,
                                              ),
                                              fontSize: 8,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${formatearCantidad(cantidadTemp)} ${p.unidad}',
                                            style: GoogleFonts.dmSans(
                                              color: Colors.black87,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          'Bs. ${totalParcial.toStringAsFixed(2)}',
                                          style: GoogleFonts.dmSans(
                                            color: colorSecundario,
                                            fontSize: 17,
                                            fontWeight: FontWeight.w900,
                                            height: 1,
                                          ),
                                        ),
                                        if (tasaDolar > 0) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            '\$${totalUsd.toStringAsFixed(2)} USD',
                                            style: GoogleFonts.dmSans(
                                              color: colorPrimario,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              height: 1,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (p.unidadesAlternas.isNotEmpty) ...[
                                const SizedBox(height: 13),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.inventory_2_rounded,
                                      color: colorSecundario,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'FORMATOS AL MAYOR',
                                        style: GoogleFonts.dmSans(
                                          color: colorSecundario,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'seleccionar',
                                      style: GoogleFonts.dmSans(
                                        color: _widgetColorMuted(esModoOscuro),
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 7),
                                SizedBox(
                                  height: 70,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: p.unidadesAlternas.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 8),
                                    itemBuilder: (context, index) {
                                      final ua = p.unidadesAlternas[index];
                                      final double factor =
                                          (ua['factor'] as num).toDouble();
                                      final double precioBulto =
                                          p.precio * factor;
                                      final double usdBulto = tasaDolar > 0
                                          ? precioBulto / tasaDolar
                                          : 0;
                                      final bool seleccionado =
                                          factorActivo == factor;

                                      return GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => seleccionarBulto(factor),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          width: 138,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: seleccionado
                                                ? colorSecundario.withValues(
                                                    alpha: 0.10,
                                                  )
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                            border: Border.all(
                                              color: seleccionado
                                                  ? colorSecundario
                                                  : colorSecundario.withValues(
                                                      alpha: 0.20,
                                                    ),
                                              width: seleccionado ? 1.4 : 1,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      '${ua['nombre']}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: GoogleFonts.dmSans(
                                                        color: Colors.black87,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                  ),
                                                  if (seleccionado)
                                                    Icon(
                                                      Icons
                                                          .check_circle_rounded,
                                                      color: colorSecundario,
                                                      size: 13,
                                                    ),
                                                ],
                                              ),
                                              const Spacer(),
                                              Text(
                                                'x${formatearCantidad(factor)} ${p.unidad}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.dmSans(
                                                  color: _widgetColorMuted(
                                                    esModoOscuro,
                                                  ),
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      'Bs. ${precioBulto.toStringAsFixed(2)}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: GoogleFonts.dmSans(
                                                        color: colorSecundario,
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                  ),
                                                  if (tasaDolar > 0)
                                                    Text(
                                                      '\$${usdBulto.toStringAsFixed(2)}',
                                                      style: GoogleFonts.dmSans(
                                                        color: colorPrimario,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                if (factorActivo != null &&
                                    bultosSeleccionados > 0) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorSecundario.withValues(
                                        alpha: 0.06,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: colorSecundario.withValues(
                                          alpha: 0.12,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.inventory_2_rounded,
                                          color: colorSecundario,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'BULTOS SELECCIONADOS',
                                                style: GoogleFonts.dmSans(
                                                  color: _widgetColorMuted(
                                                    esModoOscuro,
                                                  ),
                                                  fontSize: 7,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 0.8,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '$bultosSeleccionados x ${formatearCantidad(factorActivo!)} ${p.unidad} = ${formatearCantidad(cantidadTemp)} ${p.unidad}',
                                                style: GoogleFonts.dmSans(
                                                  color: Colors.black87,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            _BultoStepperButton(
                                              icon: Icons.remove_rounded,
                                              color: colorSecundario,
                                              onTap: () => ajustarBultos(-1),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                  ),
                                              child: Text(
                                                '$bultosSeleccionados',
                                                style: GoogleFonts.dmSans(
                                                  color: Colors.black87,
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                            _BultoStepperButton(
                                              icon: Icons.add_rounded,
                                              color: colorSecundario,
                                              onTap: () => ajustarBultos(1),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 7, 14, 14),
                        child: Row(
                          children: [
                            if (MemoriaApp.carrito.containsKey(p.id))
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  onCarritoChanged(itemKey, 0);
                                  Navigator.of(sheetContext).pop();
                                },
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.14,
                                      ),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.redAccent,
                                    size: 20,
                                  ),
                                ),
                              ),
                            if (MemoriaApp.carrito.containsKey(p.id))
                              const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  final exacta = _leerCantidadDelCampo();
                                  if (exacta <= 0) {
                                    onCarritoChanged(itemKey, 0);
                                  } else {
                                    onCarritoChanged(itemKey, exacta);
                                  }
                                  Navigator.of(sheetContext).pop();
                                },
                                child: Container(
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: colorPrimario,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'AÑADIR · BS. ${totalParcial.toStringAsFixed(2)}',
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
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  } finally {
    cantidadCtrl.dispose();
  }
}

class _BultoStepperButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _BultoStepperButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}
