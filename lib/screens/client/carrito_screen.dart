// lib/screens/client/carrito_screen.dart

import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import '../../helpers/imagen_helper.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../models/producto.dart';
import '../../constants/pedido_estados.dart';
import 'checkout_screen.dart';

class CarritoScreen extends StatefulWidget {
  final Map<String, double> carritoOriginal;
  final List<Producto> inventarioCompleto;
  final double presupuesto;
  final double gastadoDolares;

  const CarritoScreen({
    super.key,
    required this.carritoOriginal,
    required this.inventarioCompleto,
    this.presupuesto = 0,
    this.gastadoDolares = 0,
  });

  @override
  State<CarritoScreen> createState() => _CarritoScreenState();
}

class _CarritoScreenState extends State<CarritoScreen> {
  double _tasaBCV = 36.50;
  bool _cargandoTasa = true;

  bool _esModoOscuro = false;
  Color _colorPrimario = const Color(0xFF2E7D32);
  Color _colorSecundario = const Color(0xFFEF6C00);

  static const Color _ink = Color(0xFF17231A);
  static const Color _softGreen = Color(0xFFEAF5EC);
  static const Color _softOrange = Color(0xFFFFF1E6);
  static const Color _nightBg = Color(0xFF09120D);
  static const Color _nightCard = Color(0xFF122019);

  @override
  void initState() {
    super.initState();
    _obtenerTasaBCV();
    _escucharConfiguracion();
  }

  StreamSubscription<DocumentSnapshot>? _configSub;

  void _escucharConfiguracion() {
    _configSub = FirebaseFirestore.instance
        .collection('configuracion_app')
        .doc('principal')
        .snapshots()
        .listen((doc) {
          if (doc.exists && doc.data() != null) {
            final data = doc.data()!;
            final temaData = data['tema'];
            if (mounted && temaData is Map<String, dynamic>) {
              setState(() {
                _esModoOscuro = temaData['modo_oscuro'] ?? false;
                _colorPrimario = Color(
                  temaData['color_primario'] ?? 0xFF2E7D32,
                );
                _colorSecundario = Color(
                  temaData['color_secundario'] ?? 0xFFEF6C00,
                );
              });
            }
          }
        });
  }

  @override
  void dispose() {
    _configSub?.cancel();
    super.dispose();
  }

  Future<void> _obtenerTasaBCV() async {
    try {
      final response = await http.get(
        Uri.parse('https://ve.dolarapi.com/v1/dolares/oficial'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _tasaBCV = (data['promedio'] as num).toDouble();
            _cargandoTasa = false;
          });
        }
      } else if (mounted) {
        setState(() => _cargandoTasa = false);
      }
    } catch (_) {
      if (mounted) setState(() => _cargandoTasa = false);
    }
  }

  List<Map<String, dynamic>> get _itemsActivos {
    final lista = <Map<String, dynamic>>[];
    widget.carritoOriginal.forEach((cartKey, cantidad) {
      final id = MemoriaApp.productoIdDeClave(cartKey);
      final p = widget.inventarioCompleto.firstWhere(
        (prod) => prod.id == id,
        orElse: () => Producto(
          id: '0',
          nombre: 'Desconocido',
          precio: 0,
          unidad: 'Und',
          imageUrl: '',
          categoria: '',
          enExistencia: false,
          seVendePorPeso: false,
        ),
      );
      if (p.id != '0') {
        final presentation = p.presentacionPorCodigo(
          MemoriaApp.codigoPresentacionDeClave(cartKey),
        );
        lista.add({
          'producto': p,
          'cantidad': cantidad,
          'cartKey': cartKey,
          'presentacion': presentation,
        });
      }
    });
    return lista;
  }

  double get _totalBolivares {
    double total = 0;
    for (final item in _itemsActivos) {
      total +=
          (item['producto'].precio as num).toDouble() *
          (item['cantidad'] as num).toDouble();
    }
    return total;
  }

  double get _totalDolares => _tasaBCV <= 0 ? 0 : _totalBolivares / _tasaBCV;

  double get _cantidadUnidades {
    double total = 0;
    for (final item in _itemsActivos) {
      total += (item['cantidad'] as num).toDouble();
    }
    return total;
  }

  void _modificarCantidad(String idProducto, Producto p, bool sumar) {
    setState(() {
      final current = widget.carritoOriginal[idProducto] ?? 0;
      final step = p.pasoEfectivo;
      if (sumar) {
        final propuesta = redondearCantidad(current + step);
        final totalOtro = MemoriaApp.cantidadProducto(p.id) - current;
        if (p.stockIlimitado || totalOtro + propuesta <= p.stockVisible) {
          widget.carritoOriginal[idProducto] = propuesta;
        } else if (totalOtro < p.stockVisible) {
          widget.carritoOriginal[idProducto] = redondearCantidad(
            p.stockVisible - totalOtro,
          );
        }
      } else {
        if (current > step) {
          widget.carritoOriginal[idProducto] = redondearCantidad(
            current - step,
          );
        } else {
          widget.carritoOriginal.remove(idProducto);
        }
      }
    });
  }

  void _eliminarProductoCompleto(String idProducto) {
    setState(() => widget.carritoOriginal.remove(idProducto));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Producto eliminado de tu canasta',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        backgroundColor: _ink,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _guardarListaActual() async {
    final nombreCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _esModoOscuro ? _nightCard : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(
          'Guardar esta compra',
          style: GoogleFonts.dmSans(
            color: _esModoOscuro ? Colors.white : _ink,
            fontWeight: FontWeight.w800,
            fontSize: 21,
          ),
        ),
        content: TextField(
          controller: nombreCtrl,
          style: TextStyle(color: _esModoOscuro ? Colors.white : _ink),
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Ej. Mercado quincenal',
            hintStyle: const TextStyle(color: Colors.grey),
            filled: true,
            fillColor: _esModoOscuro ? Colors.white10 : const Color(0xFFF5F7F5),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(
                color: _esModoOscuro ? Colors.white60 : Colors.grey.shade600,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _colorPrimario,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            onPressed: () async {
              final nombreLista = nombreCtrl.text.trim();
              if (nombreLista.isEmpty) return;

              final prefs = await SharedPreferences.getInstance();
              final misListas =
                  prefs.getStringList('mis_listas_nombres') ?? <String>[];
              if (!misListas.contains(nombreLista)) misListas.add(nombreLista);

              await prefs.setStringList('mis_listas_nombres', misListas);
              await prefs.setString(
                'lista_data_$nombreLista',
                json.encode(widget.carritoOriginal),
              );

              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Lista "$nombreLista" guardada',
                    style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
                  ),
                  backgroundColor: _colorPrimario,
                  behavior: SnackBarBehavior.floating,
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              );
            },
            child: Text(
              'Guardar',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    nombreCtrl.dispose();
  }

  Future<void> _verMisListasGuardadas() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> misListas =
        prefs.getStringList('mis_listas_nombres') ?? <String>[];
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final cardColor = _esModoOscuro ? _nightCard : Colors.white;
          final titleColor = _esModoOscuro ? Colors.white : _ink;

          return Container(
            height: MediaQuery.of(context).size.height * 0.70,
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(32),
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 46,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _softOrange,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.bookmark_rounded,
                        color: _colorSecundario,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mis listas',
                            style: GoogleFonts.dmSans(
                              fontSize: 23,
                              fontWeight: FontWeight.w900,
                              color: titleColor,
                            ),
                          ),
                          Text(
                            'Tus compras guardadas para repetirlas cuando quieras',
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: _esModoOscuro
                                  ? Colors.white54
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Expanded(
                  child: misListas.isEmpty
                      ? _buildEmptyListsState()
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: misListas.length,
                          itemBuilder: (c, i) {
                            final nombreLista = misListas[i];
                            return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: _esModoOscuro
                                        ? Colors.white.withValues(alpha: .04)
                                        : const Color(0xFFF8FAF8),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: _esModoOscuro
                                          ? Colors.white10
                                          : const Color(0xFFE7ECE8),
                                    ),
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 5,
                                    ),
                                    leading: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: _softGreen,
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      child: Icon(
                                        Icons.shopping_basket_rounded,
                                        color: _colorPrimario,
                                      ),
                                    ),
                                    title: Text(
                                      nombreLista,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.dmSans(
                                        fontWeight: FontWeight.w800,
                                        color: titleColor,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'Toca para cargar esta compra',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 11.5,
                                        color: _esModoOscuro
                                            ? Colors.white54
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Eliminar lista',
                                      icon: Icon(
                                        Icons.delete_outline_rounded,
                                        color: Colors.redAccent.shade200,
                                      ),
                                      onPressed: () async {
                                        misListas.remove(nombreLista);
                                        await prefs.setStringList(
                                          'mis_listas_nombres',
                                          misListas,
                                        );
                                        await prefs.remove(
                                          'lista_data_$nombreLista',
                                        );
                                        setModalState(() {});
                                      },
                                    ),
                                    onTap: () async {
                                      final dataJson = prefs.getString(
                                        'lista_data_$nombreLista',
                                      );
                                      if (dataJson == null) return;

                                      final decoded =
                                          json.decode(dataJson)
                                              as Map<String, dynamic>;
                                      setState(() {
                                        widget.carritoOriginal.clear();
                                        decoded.forEach((k, v) {
                                          widget.carritoOriginal[k] = (v as num)
                                              .toDouble();
                                        });
                                      });

                                      if (!context.mounted) return;
                                      Navigator.pop(context);
                                    },
                                  ),
                                )
                                .animate()
                                .fadeIn(duration: 240.ms)
                                .slideX(begin: .06, end: 0, duration: 280.ms);
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyListsState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: _softGreen,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.bookmark_border_rounded,
              size: 38,
              color: _colorPrimario,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Aún no tienes listas',
            style: GoogleFonts.dmSans(
              color: _esModoOscuro ? Colors.white : _ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Guarda una compra para volver a pedirla más rápido.',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(
              color: _esModoOscuro ? Colors.white54 : Colors.grey.shade600,
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = _esModoOscuro ? _nightBg : const Color(0xFFF6F9F6);
    final surface = _esModoOscuro ? _nightCard : Colors.white;
    final primaryText = _esModoOscuro ? Colors.white : _ink;
    final secondaryText = _esModoOscuro
        ? Colors.white60
        : const Color(0xFF68746B);
    final hasItems = widget.carritoOriginal.isNotEmpty;

    return Scaffold(
      backgroundColor: bg,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                pinned: true,
                elevation: 0,
                backgroundColor: bg.withValues(alpha: .94),
                surfaceTintColor: Colors.transparent,
                toolbarHeight: 76,
                leadingWidth: 70,
                leading: Padding(
                  padding: const EdgeInsets.only(left: 16, top: 10, bottom: 10),
                  child: _topIcon(
                    Icons.arrow_back_rounded,
                    primaryText,
                    () => Navigator.pop(context),
                  ),
                ),
                titleSpacing: 0,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'MI BOJÓ',
                          style: GoogleFonts.dmSans(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.3,
                            color: _colorPrimario,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: _colorSecundario,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasItems ? 'Tu canasta' : 'Empieza tu compra',
                      style: GoogleFonts.dmSans(
                        fontSize: 19,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.45,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (hasItems)
                    _topIcon(
                      Icons.more_horiz_rounded,
                      primaryText,
                      _mostrarOpcionesCarrito,
                    ),
                  const SizedBox(width: 14),
                ],
              ),

              if (!hasItems)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _buildEmptyCanasta(primaryText, secondaryText),
                )
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: _buildHeroCanasta(primaryText, secondaryText)
                        .animate()
                        .fadeIn(duration: 320.ms)
                        .slideY(begin: .04, end: 0, duration: 420.ms),
                  ),
                ),
                SliverToBoxAdapter(child: _buildSectionHeader(secondaryText)),
                SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final item = _itemsActivos[index];
                    return _buildModernProduct(
                      item['producto'] as Producto,
                      item['cantidad'] as double,
                      index,
                      item['cartKey'] as String,
                      item['presentacion'] as Map<String, dynamic>,
                    );
                  }, childCount: _itemsActivos.length),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 200),
                    child: _buildSmartFooter(
                      surface,
                      primaryText,
                      secondaryText,
                    ),
                  ),
                ),
              ],
            ],
          ),

          if (hasItems)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: SafeArea(
                top: false,
                child:
                    _buildCheckoutDock(bg, surface, primaryText, secondaryText)
                        .animate()
                        .slideY(
                          begin: 1,
                          end: 0,
                          duration: 500.ms,
                          curve: Curves.easeOutCubic,
                        )
                        .fadeIn(duration: 350.ms),
              ),
            ),
        ],
      ),
    );
  }

  Widget _topIcon(IconData icon, Color iconColor, VoidCallback onTap) {
    return Material(
      color: _esModoOscuro
          ? Colors.white.withValues(alpha: .055)
          : Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildHeroCanasta(Color primaryText, Color secondaryText) {
    final total = _totalBolivares;
    final usd = _totalDolares;
    final units = _cantidadUnidades;
    final progress = ((total / 1000).clamp(0.0, 1.0)).toDouble();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _esModoOscuro
              ? [const Color(0xFF173021), const Color(0xFF102019)]
              : [const Color(0xFFEFF8F0), const Color(0xFFFFF8F1)],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: _esModoOscuro ? Colors.white10 : const Color(0xFFE1EAE2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _colorPrimario,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.shopping_basket_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CANASTA EN CONSTRUCCIÓN',
                      style: GoogleFonts.dmSans(
                        fontSize: 9.5,
                        letterSpacing: 1.35,
                        fontWeight: FontWeight.w900,
                        color: _colorPrimario,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Lo que vas a llevar hoy',
                      style: GoogleFonts.dmSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _esModoOscuro
                      ? Colors.white.withValues(alpha: .06)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_itemsActivos.length} artículos',
                  style: GoogleFonts.dmSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ESTIMADO',
                      style: GoogleFonts.dmSans(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: secondaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bs. ${_formatMoney(total)}',
                      style: GoogleFonts.dmSans(
                        fontSize: 31,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                        color: _colorSecundario,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _cargandoTasa
                          ? 'Calculando referencia…'
                          : '\$${_formatMoney(usd)} a tasa BCV',
                      style: GoogleFonts.dmSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _colorPrimario,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${_formatQuantity(units)} unidades',
                    style: GoogleFonts.dmSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: secondaryText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 74,
                    child: LinearProgressIndicator(
                      value: progress == 0 ? .02 : progress,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(20),
                      backgroundColor: _esModoOscuro
                          ? Colors.white.withValues(alpha: .07)
                          : Colors.white,
                      valueColor: AlwaysStoppedAnimation<Color>(_colorPrimario),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (widget.presupuesto > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _esModoOscuro
                    ? Colors.white.withValues(alpha: .05)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Builder(
                builder: (context) {
                  final restante = (widget.presupuesto - usd).clamp(
                    0,
                    double.infinity,
                  );
                  final excedido = usd > widget.presupuesto;
                  return Row(
                    children: [
                      Icon(
                        excedido
                            ? Icons.warning_amber_rounded
                            : Icons.savings_rounded,
                        size: 16,
                        color: excedido
                            ? const Color(0xFFE85C5C)
                            : _colorPrimario,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          excedido
                              ? 'Te pasaste \$${(usd - widget.presupuesto).toStringAsFixed(2)} de tu presupuesto'
                              : 'Presupuesto disponible: \$${restante.toStringAsFixed(2)} de \$${widget.presupuesto.toStringAsFixed(2)}',
                          style: GoogleFonts.dmSans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: excedido
                                ? const Color(0xFFE85C5C)
                                : primaryText,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeader(Color secondaryText) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 6, 22, 8),
      child: Row(
        children: [
          Text(
            'TU COMPRA',
            style: GoogleFonts.dmSans(
              fontSize: 10,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w900,
              color: secondaryText,
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: _guardarListaActual,
            icon: Icon(
              Icons.bookmark_add_outlined,
              size: 16,
              color: _colorPrimario,
            ),
            label: Text(
              'Guardar',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: _colorPrimario,
              ),
            ),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModernProduct(
    Producto p,
    double cant,
    int index,
    String cartKey,
    Map<String, dynamic> presentacion,
  ) {
    final primaryText = _esModoOscuro ? Colors.white : _ink;
    final secondaryText = _esModoOscuro
        ? Colors.white54
        : const Color(0xFF758078);
    final line = _esModoOscuro ? Colors.white10 : const Color(0xFFE7ECE8);
    final unitPrice = (p.precio as num).toDouble();
    final itemTotal = unitPrice * cant;

    String bultoInfo = '';
    if (p.unidadesAlternas.isNotEmpty && !p.seVendePorPeso) {
      for (final ua in p.unidadesAlternas) {
        final double factor = (ua['factor'] as num).toDouble();
        if (cant > 0 && cant % factor == 0 && cant >= factor) {
          final numBultos = (cant / factor).toInt();
          bultoInfo =
              '$numBultos x ${ua['nombre']} (${factor.toInt()} ${p.unidad})';
          break;
        }
      }
    }

    return Dismissible(
      key: ValueKey('cart_$cartKey'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async => true,
      background: Container(
        margin: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        decoration: BoxDecoration(
          color: const Color(0xFFE85C5C),
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 28),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Colors.white,
          size: 25,
        ),
      ),
      onDismissed: (_) => _eliminarProductoCompleto(cartKey),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child:
            Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: line)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildProductImage(
                        p,
                        presentacion['imageUrl']?.toString() ?? '',
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.nombre,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 15,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                            Text(
                              presentacion['nombre']?.toString() ??
                                  p.unidadVenta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 10,
                                color: secondaryText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (bultoInfo.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _colorSecundario.withValues(
                                    alpha: 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  bultoInfo,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w800,
                                    color: _colorSecundario,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _esModoOscuro
                                        ? Colors.white.withValues(alpha: .05)
                                        : const Color(0xFFF1F4F1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${_formatQuantity(cant)} ${presentacion['nombre']}',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: secondaryText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Flexible(
                                  child: Text(
                                    'Bs. ${_formatMoney(unitPrice)} / ${presentacion['nombre']}',
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: secondaryText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Bs. ${_formatMoney(itemTotal)}',
                              style: GoogleFonts.dmSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: _colorSecundario,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _buildQuantityControl(p, cant, cartKey),
                    ],
                  ),
                )
                .animate()
                .fadeIn(duration: 220.ms, delay: (index * 35).ms)
                .slideX(
                  begin: .035,
                  end: 0,
                  duration: 260.ms,
                  delay: (index * 35).ms,
                ),
      ),
    );
  }

  Widget _buildProductImage(Producto p, String imageUrl) {
    final fallback = p.categoria.toLowerCase().contains('fruta')
        ? const Color(0xFFFFF0E6)
        : const Color(0xFFEFF7F0);

    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        color: _esModoOscuro ? Colors.white.withValues(alpha: .045) : fallback,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageUrl.isEmpty
          ? Icon(
              Icons.eco_rounded,
              color: _colorPrimario.withValues(alpha: .45),
              size: 31,
            )
          : CachedNetworkImage(
              imageUrl: urlImagenOptimizada(imageUrl),
              fit: BoxFit.cover,
              placeholder: (_, __) => Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _colorPrimario.withValues(alpha: .45),
                  ),
                ),
              ),
              errorWidget: (_, __, ___) => Icon(
                Icons.image_not_supported_outlined,
                color: _colorPrimario.withValues(alpha: .35),
                size: 28,
              ),
            ),
    );
  }

  Widget _buildQuantityControl(Producto p, double cant, String cartKey) {
    final bg = _esModoOscuro
        ? Colors.white.withValues(alpha: .06)
        : const Color(0xFFF3F6F3);
    final text = _esModoOscuro ? Colors.white : _ink;

    return Container(
      width: 44,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _qtyButton(
            Icons.add_rounded,
            text,
            () => _modificarCantidad(cartKey, p, true),
          ),
          SizedBox(
            height: 28,
            child: Center(
              child: Text(
                _formatQuantity(cant),
                style: GoogleFonts.dmSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: text,
                ),
              ),
            ),
          ),
          _qtyButton(
            cant <= p.pasoEfectivo
                ? Icons.delete_outline_rounded
                : Icons.remove_rounded,
            cant <= p.pasoEfectivo ? const Color(0xFFE85C5C) : _colorSecundario,
            () => _modificarCantidad(cartKey, p, false),
          ),
        ],
      ),
    );
  }

  Widget _qtyButton(IconData icon, Color color, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 29,
          width: 44,
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }

  Widget _buildSmartFooter(
    Color surface,
    Color primaryText,
    Color secondaryText,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _esModoOscuro ? Colors.white10 : const Color(0xFFE6ECE7),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _softGreen,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.lightbulb_outline_rounded,
              color: _colorPrimario,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Antes de pagar, revisa tu canasta',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Puedes ajustar cantidades o guardar esta compra para repetirla después.',
                  style: GoogleFonts.dmSans(
                    fontSize: 10.5,
                    height: 1.35,
                    color: secondaryText,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _verMisListasGuardadas,
            icon: Icon(Icons.chevron_right_rounded, color: secondaryText),
            tooltip: 'Mis listas',
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutDock(
    Color bg,
    Color surface,
    Color primaryText,
    Color secondaryText,
  ) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(17, 13, 17, 13),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: _esModoOscuro ? Colors.white10 : const Color(0xFFE4EAE5),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _esModoOscuro ? .28 : .13),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL DE LA CANASTA',
                        style: GoogleFonts.dmSans(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.35,
                          color: secondaryText,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Bs. ${_formatMoney(_totalBolivares)}',
                        style: GoogleFonts.dmSans(
                          fontSize: 24,
                          height: 1,
                          letterSpacing: -.65,
                          fontWeight: FontWeight.w900,
                          color: _colorSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: _esModoOscuro
                        ? Colors.white.withValues(alpha: .05)
                        : const Color(0xFFF2F6F2),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _cargandoTasa
                            ? 'BCV…'
                            : '≈ \$${_formatMoney(_totalDolares)}',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: _colorPrimario,
                        ),
                      ),
                      Text(
                        '${_itemsActivos.length} artículos',
                        style: GoogleFonts.dmSans(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: _checkoutButton(
                    icon: Icons.storefront_rounded,
                    label: 'APARTAR',
                    color: _colorPrimario,
                    onTap: _abrirApartado,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _checkoutButton(
                    icon: Icons.delivery_dining_rounded,
                    label: 'DELIVERY',
                    color: _colorSecundario,
                    onTap: _abrirDelivery,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _checkoutButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: SizedBox(
          height: 49,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 7),
              Text(
                label,
                style: GoogleFonts.dmSans(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyCanasta(Color primaryText, Color secondaryText) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 122,
                height: 122,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _esModoOscuro
                        ? [const Color(0xFF183722), const Color(0xFF102018)]
                        : [const Color(0xFFEAF6EC), const Color(0xFFFFF0E5)],
                  ),
                ),
                child: Icon(
                  Icons.shopping_basket_rounded,
                  size: 58,
                  color: _colorPrimario,
                ),
              ),
              Positioned(
                right: -4,
                top: 2,
                child: Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    color: _colorSecundario,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _esModoOscuro ? _nightBg : const Color(0xFFF6F9F6),
                      width: 5,
                    ),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ],
          ).animate().scale(
            begin: const Offset(.88, .88),
            end: const Offset(1, 1),
            duration: 600.ms,
            curve: Curves.easeOutBack,
          ),
          const SizedBox(height: 30),
          Text(
            'Aquí empieza tu canasta',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -.55,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: Text(
              'Arma tu compra poco a poco y descubre cuánto vas a gastar antes de confirmar.',
              textAlign: TextAlign.center,
              style: GoogleFonts.dmSans(
                fontSize: 13.5,
                height: 1.45,
                color: secondaryText,
              ),
            ),
          ),
          const SizedBox(height: 26),
          SizedBox(
            width: 235,
            child: Material(
              color: _colorPrimario,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(18),
                child: const SizedBox(
                  height: 52,
                  child: Center(
                    child: Text(
                      'EXPLORAR CATÁLOGO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .8,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: _verMisListasGuardadas,
            icon: Icon(
              Icons.bookmark_border_rounded,
              size: 17,
              color: _colorSecundario,
            ),
            label: Text(
              'Ver mis listas guardadas',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: _colorSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatMoney(double value) => value.toStringAsFixed(2);

  String _formatQuantity(double value) => formatearCantidad(value);

  void _mostrarOpcionesCarrito() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final card = _esModoOscuro ? _nightCard : Colors.white;
        final text = _esModoOscuro ? Colors.white : _ink;

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          decoration: BoxDecoration(
            color: card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 46,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(height: 20),
              _optionTile(
                icon: Icons.bookmark_add_rounded,
                title: 'Guardar esta compra',
                color: _colorPrimario,
                onTap: () {
                  Navigator.pop(context);
                  _guardarListaActual();
                },
                textColor: text,
              ),
              _optionTile(
                icon: Icons.folder_special_rounded,
                title: 'Ver mis listas',
                color: _colorSecundario,
                onTap: () {
                  Navigator.pop(context);
                  _verMisListasGuardadas();
                },
                textColor: text,
              ),
              _optionTile(
                icon: Icons.delete_sweep_rounded,
                title: 'Vaciar canasta',
                color: Colors.redAccent,
                onTap: () {
                  Navigator.pop(context);
                  _confirmarVaciarCarrito();
                },
                textColor: text,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _optionTile({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
    required Color textColor,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: GoogleFonts.dmSans(
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: _esModoOscuro ? Colors.white38 : Colors.grey.shade400,
      ),
      onTap: onTap,
    );
  }

  Future<void> _confirmarVaciarCarrito() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _esModoOscuro ? _nightCard : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: Text(
          '¿Vaciar tu canasta?',
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.w900,
            color: _esModoOscuro ? Colors.white : _ink,
          ),
        ),
        content: Text(
          'Se eliminarán todos los productos de la compra actual.',
          style: GoogleFonts.dmSans(
            color: _esModoOscuro ? Colors.white60 : Colors.grey.shade600,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              'Vaciar',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => widget.carritoOriginal.clear());
    }
  }

  void _abrirApartado() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          tipo: TipoPedido.apartado,
          carrito: widget.carritoOriginal,
          itemsActivos: _itemsActivos,
          totalBs: _totalBolivares,
          totalUsd: _totalDolares,
          onOrdenCompletada: () =>
              setState(() => widget.carritoOriginal.clear()),
        ),
      ),
    );
  }

  void _abrirDelivery() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          tipo: TipoPedido.delivery,
          carrito: widget.carritoOriginal,
          itemsActivos: _itemsActivos,
          totalBs: _totalBolivares,
          totalUsd: _totalDolares,
          onOrdenCompletada: () =>
              setState(() => widget.carritoOriginal.clear()),
        ),
      ),
    );
  }
}
