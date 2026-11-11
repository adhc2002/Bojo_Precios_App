import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../helpers/imagen_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../models/producto.dart';
import '../../../services/inventario_service.dart';

class ScannerScreen extends StatefulWidget {
  final bool modoInventario;
  const ScannerScreen({super.key, this.modoInventario = false});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with TickerProviderStateMixin {
  late MobileScannerController _cameraController;
  late final AnimationController _pulseCtrl;
  StreamSubscription<dynamic>? _configSub;
  Timer? _seguroProcesando;
  bool _isProcessing = false;
  bool _isTorchOn = false;
  bool _inventarioListo = false;
  String? _ultimoCodigo;
  DateTime? _ultimoScanAt;
  int _itemsCarrito = 0;

  // 🚀 VARIABLES DE TEMA DINÁMICO (Conectadas al Admin)
  bool _esModoOscuro = true;
  Color _colorPrimario = const Color(0xFF2E7D32);
  Color _colorSecundario = const Color(0xFFEF6C00);
  Color _colorTextoP = Colors.white;
  Color _colorTextoS = Colors.white70;
  String _fuente = 'Poppins';
  double _radioBordes = 20.0;
  String _estiloBotones = 'Pill';

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _cameraController = MobileScannerController(
      facing: CameraFacing.back,
      torchEnabled: false,
      detectionSpeed: DetectionSpeed.noDuplicates,
      detectionTimeoutMs: 900,
    );
    _itemsCarrito = MemoriaApp.carrito.length;
    _escucharConfiguracion();
    _cargarInventarioRapido();
    // Si el inventario tarda, el escáner sigue listo para buscar por red.
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (mounted && !_inventarioListo) {
        setState(() => _inventarioListo = InventarioService.instance.listo);
      }
    });
  }

  @override
  void dispose() {
    _seguroProcesando?.cancel();
    _configSub?.cancel();
    _pulseCtrl.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  void _escucharConfiguracion() {
    _configSub?.cancel();
    _configSub = FirebaseFirestore.instance
        .collection('configuracion_app')
        .doc('principal')
        .snapshots()
        .listen((doc) {
          if (doc.exists && doc.data() != null) {
            var data = doc.data() as Map<String, dynamic>;
            if (mounted && data.containsKey('tema')) {
              var temaData = data['tema'];
              setState(() {
                _esModoOscuro = temaData['modo_oscuro'] ?? true;
                _colorPrimario = Color(
                  temaData['color_primario'] ?? 0xFF2E7D32,
                );
                _colorSecundario = Color(
                  temaData['color_secundario'] ?? 0xFFEF6C00,
                );
                _colorTextoP = Color(
                  temaData['color_texto_p'] ??
                      (_esModoOscuro ? 0xFFFFFFFF : 0xFF212121),
                );
                _colorTextoS = Color(
                  temaData['color_texto_s'] ??
                      (_esModoOscuro ? 0xB3FFFFFF : 0x8A000000),
                );
                _fuente = temaData['fuente'] ?? 'Poppins';
                _radioBordes = (temaData['radio_bordes'] ?? 20.0).toDouble();
                _estiloBotones = temaData['estilo_botones'] ?? 'Pill';
              });
            }
          }
        });
  }

  Future<void> _cargarInventarioRapido() async {
    final inv = InventarioService.instance;
    try {
      await inv.cargarConfigBase().timeout(const Duration(seconds: 3));
      final ok = await inv.cargar().timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() {
        _inventarioListo = ok || inv.listo;
        _itemsCarrito = MemoriaApp.carrito.length;
      });
      if (!ok) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        final ok2 = await inv
            .cargar(forzar: true)
            .timeout(const Duration(seconds: 10))
            .catchError((_) => false);
        if (mounted) setState(() => _inventarioListo = ok2 || inv.listo);
      }
    } catch (_) {
      if (mounted) setState(() => _inventarioListo = inv.listo);
    }
  }

  bool _esRepetido(String code) {
    final now = DateTime.now();
    if (_ultimoCodigo == code &&
        _ultimoScanAt != null &&
        now.difference(_ultimoScanAt!) < const Duration(milliseconds: 1600)) {
      return true;
    }
    _ultimoCodigo = code;
    _ultimoScanAt = now;
    return false;
  }

  void _iniciarProcesando() {
    _seguroProcesando?.cancel();
    _seguroProcesando = Timer(const Duration(seconds: 12), () {
      if (mounted && _isProcessing) _finalizarProcesando();
    });
    if (mounted) setState(() => _isProcessing = true);
  }

  void _finalizarProcesando() {
    _seguroProcesando?.cancel();
    _seguroProcesando = null;
    if (mounted && _isProcessing) setState(() => _isProcessing = false);
  }

  void _buscarProductoEnFirebase(String codigoLeido) async {
    if (codigoLeido.isEmpty) return;
    if (_esRepetido(codigoLeido)) {
      _finalizarProcesando();
      return;
    }

    if (widget.modoInventario) {
      HapticFeedback.heavyImpact();
      Navigator.pop(context, codigoLeido);
      return;
    }

    // 🚀 MEJORA: Ahora atrapa tanto Listas '[' como Mapas '{' para leer los QR de los carritos sin importar cómo se generaron
    if ((codigoLeido.startsWith('[') && codigoLeido.endsWith(']')) ||
        (codigoLeido.startsWith('{') && codigoLeido.endsWith('}'))) {
      _procesarListaQR(codigoLeido);
      return;
    }

    try {
      // Lookup en memoria O(1) — sin red si ya está el inventario
      final local = InventarioService.instance.buscar(codigoLeido);
      if (local != null) {
        await _armarYMostrarProducto(local, codigoLeido);
        return;
      }

      // Si el inventario aún no está listo, esperarlo un momento (no la red entera).
      if (!InventarioService.instance.listo) {
        try {
          await InventarioService.instance
              .cargar()
              .timeout(const Duration(seconds: 4));
        } catch (_) {}
        final local2 = InventarioService.instance.buscar(codigoLeido);
        if (local2 != null) {
          await _armarYMostrarProducto(local2, codigoLeido);
          return;
        }
      }

      final coleccion = FirebaseFirestore.instance.collection('productos');
      DocumentSnapshot<Map<String, dynamic>>? docPrincipal;
      try {
        docPrincipal = await coleccion
            .doc(codigoLeido)
            .get(const GetOptions(source: Source.cache))
            .timeout(const Duration(seconds: 2));

        if (!docPrincipal.exists) {
          docPrincipal = await coleccion
              .doc(codigoLeido)
              .get()
              .timeout(const Duration(seconds: 4));
        }
      } catch (_) {
        docPrincipal = null;
      }

      if (docPrincipal != null && docPrincipal.exists) {
        final data = docPrincipal.data() ?? {};
        final inv = InventarioService.instance;
        final disp = calcularDisponibilidad(
          data: data,
          sede: inv.sede,
          limiteGlobal: inv.limiteGlobal,
        );
        await _armarYMostrarProducto(
          Producto(
            id: docPrincipal.id,
            nombre: data['nombre'] ?? 'Desconocido',
            precio: ((data['precio'] ?? 0) as num).toDouble(),
            unidad: data['unidad'] ?? 'Und',
            imageUrl: data['imageUrl'] ?? '',
            categoria: data['categoria'] ?? 'OTROS',
            enExistencia: disp.existeRealmente,
            seVendePorPeso: data['seVendePorPeso'] ?? false,
            stockVisible: disp.stockVisible,
            paso: (data['paso'] as num?)?.toDouble(),
            unidadesAlternas: data['unidades_alternas'] != null
                ? List<Map<String, dynamic>>.from(data['unidades_alternas'])
                : [],
          ),
          codigoLeido,
        );
        return;
      }

      var queryVariante = await coleccion
          .where('codigos_adicionales', arrayContains: codigoLeido)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 5));
      if (queryVariante.docs.isNotEmpty) {
        final variantDoc = queryVariante.docs.first;
        final data = variantDoc.data();
        final inv = InventarioService.instance;
        final disp = calcularDisponibilidad(
          data: data,
          sede: inv.sede,
          limiteGlobal: inv.limiteGlobal,
        );
        await _armarYMostrarProducto(
          Producto(
            id: variantDoc.id,
            nombre: data['nombre'] ?? 'Desconocido',
            precio: ((data['precio'] ?? 0) as num).toDouble(),
            unidad: data['unidad'] ?? 'Und',
            imageUrl: data['imageUrl'] ?? '',
            categoria: data['categoria'] ?? 'OTROS',
            enExistencia: disp.existeRealmente,
            seVendePorPeso: data['seVendePorPeso'] ?? false,
            stockVisible: disp.stockVisible,
            paso: (data['paso'] as num?)?.toDouble(),
            unidadesAlternas: data['unidades_alternas'] != null
                ? List<Map<String, dynamic>>.from(data['unidades_alternas'])
                : [],
          ),
          codigoLeido,
        );
        return;
      }

      var queryReporte = await FirebaseFirestore.instance
          .collection('reportes_codigos')
          .where('codigo', isEqualTo: codigoLeido)
          .limit(1)
          .get()
          .timeout(const Duration(seconds: 5));

      if (queryReporte.docs.isNotEmpty) {
        _mostrarMensaje(
          'Este código ya fue reportado. ¡Gracias!',
          icono: Icons.pending_actions,
        );
        _finalizarProcesando();
        return;
      }

      await _mostrarDialogoBuscadorColaborativo(codigoLeido);
    } catch (e) {
      debugPrint('Error scan: $e');
      _mostrarMensaje('Revisa tu conexión.', esError: true);
      _finalizarProcesando();
    }
  }

  // 🚀 TARJETA DE PRODUCTO DINÁMICA
  Future<void> _armarYMostrarProducto(Producto p, String code) async {
    HapticFeedback.mediumImpact();
    _seguroProcesando?.cancel(); // el sheet mantiene el control del estado
    double cantidadLlevada = MemoriaApp.carrito[p.id] ?? 0.0;
    double nuevaCantidad;
    if (p.esPorGramos) {
      nuevaCantidad = p.pasoEfectivo;
    } else if (p.pasoEfectivo < 1 && !p.seVendePorPeso) {
      nuevaCantidad = p.pasoEfectivo;
    } else {
      nuevaCantidad = p.pasoEfectivo >= 1 ? p.pasoEfectivo : 1.0;
    }

    final Color cardColor = _esModoOscuro
        ? const Color(0xFF0F172A)
        : Colors.white;
    final Color bgColor = _esModoOscuro
        ? const Color(0xFF020617)
        : Colors.grey.shade100;

    dynamic resultado = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          double totalAnadir = p.precio * nuevaCantidad;

          return Container(
            padding: EdgeInsets.only(
              top: 12,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 30,
            ),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(_radioBordes),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 20,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: _esModoOscuro ? Colors.white24 : Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 25),

                Row(
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(
                          _estiloBotones == 'Square' ? 8 : _radioBordes,
                        ),
                        border: Border.all(
                          color: _esModoOscuro
                              ? Colors.white12
                              : Colors.grey.shade200,
                        ),
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: p.imageUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: urlImagenOptimizada(p.imageUrl),
                              fit: BoxFit.cover,
                            )
                          : Icon(
                              Icons.inventory_2,
                              color: _esModoOscuro
                                  ? Colors.white24
                                  : Colors.grey,
                            ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.nombre,
                            style: GoogleFonts.getFont(
                              _fuente,
                              color: _colorTextoP,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                            ),
                            maxLines: 2,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            p.categoria,
                            style: GoogleFonts.getFont(
                              _fuente,
                              color: _colorSecundario,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Bs. ${p.precio.toStringAsFixed(2)}',
                            style: GoogleFonts.getFont(
                              _fuente,
                              color: _colorPrimario,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 30),

                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(_radioBordes),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _botonContador(
                        Icons.remove,
                        () => setModalState(() {
                          if (nuevaCantidad > p.pasoEfectivo) {
                            nuevaCantidad = redondearCantidad(
                              nuevaCantidad - p.pasoEfectivo,
                            );
                          }
                        }),
                        bgColor,
                      ),
                      Column(
                        children: [
                          Text(
                            '${formatearCantidad(nuevaCantidad)} ${p.unidadVenta}',
                            style: GoogleFonts.getFont(
                              _fuente,
                              color: _colorTextoP,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Total: Bs. ${totalAnadir.toStringAsFixed(2)}',
                            style: GoogleFonts.getFont(
                              _fuente,
                              color: _colorTextoS,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      _botonContador(
                        Icons.add,
                        () => setModalState(
                          () => nuevaCantidad = redondearCantidad(
                            nuevaCantidad + p.pasoEfectivo,
                          ),
                        ),
                        bgColor,
                        esMas: true,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _colorPrimario,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          _estiloBotones == 'Square' ? 8 : _radioBordes,
                        ),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () {
                      if (nuevaCantidad > 0) {
                        final total =
                            redondearCantidad(cantidadLlevada + nuevaCantidad);
                        if (p.stockIlimitado || total <= p.stockVisible) {
                          MemoriaApp.carrito[p.id] = total;
                          unawaited(MemoriaApp.guardar());
                        } else {
                          _mostrarMensaje(
                            'Solo quedan ${formatearCantidad(p.stockVisible)} '
                            '${p.unidadVenta} en stock.',
                            esError: true,
                          );
                          return;
                        }
                      }
                      Navigator.pop(context, nuevaCantidad > 0);
                    },
                    child: Text(
                      'AÑADIR A MI CANASTA',
                      style: GoogleFonts.getFont(
                        _fuente,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (!mounted) return;
    setState(() {
      _isProcessing = false;
      _itemsCarrito = MemoriaApp.carrito.length;
    });
    if (resultado == true) {
      HapticFeedback.heavyImpact();
      _mostrarMensaje(
        '¡Listo! ${p.nombre} en tu canasta',
        icono: Icons.check_circle,
      );
    }
  }

  Widget _botonContador(
    IconData icon,
    VoidCallback onTap,
    Color bgColor, {
    bool esMas = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(_estiloBotones == 'Square' ? 8 : 15),
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: esMas
              ? _colorPrimario
              : (_esModoOscuro ? Colors.white10 : Colors.grey.shade300),
          borderRadius: BorderRadius.circular(
            _estiloBotones == 'Square' ? 8 : 15,
          ),
        ),
        child: Icon(icon, color: esMas ? Colors.white : _colorTextoP, size: 24),
      ),
    );
  }

  // 🚀 BUSCADOR COLABORATIVO DINÁMICO
  Future<void> _mostrarDialogoBuscadorColaborativo(String codigo) async {
    _seguroProcesando?.cancel();
    String query = '';
    TextEditingController searchCtrl = TextEditingController();
    final Color cardColor = _esModoOscuro
        ? const Color(0xFF0F172A)
        : Colors.white;
    final Color bgColor = _esModoOscuro
        ? const Color(0xFF020617)
        : Colors.grey.shade100;

    dynamic resultadoSeleccion = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final resultados = InventarioService.instance.productos
              .where(
                (p) =>
                    p.enExistencia &&
                    p.nombre.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            padding: EdgeInsets.only(
              top: 15,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 10,
            ),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(_radioBordes),
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 50,
                  height: 5,
                  decoration: BoxDecoration(
                    color: _esModoOscuro ? Colors.white24 : Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Código no registrado 🕵️‍♂️',
                  style: GoogleFonts.getFont(
                    _fuente,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _colorTextoP,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Ayúdanos a encontrar este producto en la lista.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.getFont(
                    _fuente,
                    color: _colorTextoS,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),

                TextField(
                  controller: searchCtrl,
                  style: GoogleFonts.getFont(_fuente, color: _colorTextoP),
                  onChanged: (val) => setModalState(() => query = val),
                  decoration: InputDecoration(
                    hintText: 'Ej: Harina PAN, Azúcar...',
                    hintStyle: GoogleFonts.getFont(
                      _fuente,
                      color: _colorTextoS,
                    ),
                    prefixIcon: Icon(Icons.search, color: _colorPrimario),
                    filled: true,
                    fillColor: bgColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide(color: _colorPrimario, width: 2),
                    ),
                  ),
                ),
                const SizedBox(height: 15),

                Expanded(
                  child: resultados.isEmpty
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 50,
                              color: _esModoOscuro
                                  ? Colors.white12
                                  : Colors.grey[300],
                            ),
                            const SizedBox(height: 15),
                            Text(
                              'No encontramos nada con ese nombre.',
                              style: GoogleFonts.getFont(
                                _fuente,
                                color: _colorTextoS,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          itemCount: resultados.length,
                          itemBuilder: (context, index) {
                            final p = resultados[index];
                            return Card(
                              elevation: 0,
                              color: bgColor,
                              margin: const EdgeInsets.only(bottom: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: ListTile(
                                leading: Container(
                                  width: 45,
                                  height: 45,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    image: DecorationImage(
                                      image: CachedNetworkImageProvider(
                                        p.imageUrl.isNotEmpty
                                            ? p.imageUrl
                                            : 'https://images.unsplash.com/photo-1542838132-92c53300491e?q=80&w=300',
                                      ),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                title: Text(
                                  p.nombre,
                                  style: GoogleFonts.getFont(
                                    _fuente,
                                    color: _colorTextoP,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  'Bs. ${p.precio.toStringAsFixed(2)} x ${p.unidadVenta}',
                                  style: GoogleFonts.getFont(
                                    _fuente,
                                    color: _colorPrimario,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.add_shopping_cart,
                                  size: 20,
                                  color: _colorPrimario,
                                ),
                                onTap: () => Navigator.pop(context, p),
                              ),
                            );
                          },
                        ),
                ),
                const Divider(color: Colors.white10),
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, 'aporte_manual'),
                  icon: Icon(Icons.volunteer_activism, color: _colorSecundario),
                  label: Text(
                    'No está en la lista (Aporte Comunitario)',
                    style: GoogleFonts.getFont(
                      _fuente,
                      color: _colorSecundario,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (resultadoSeleccion is Producto) {
      try {
        await FirebaseFirestore.instance.collection('reportes_codigos').add({
          'codigo': codigo,
          'producto_id': resultadoSeleccion.id,
          'nombre_sugerido': resultadoSeleccion.nombre,
          'tipo': 'VINCULAR_CODIGO',
          'fecha': FieldValue.serverTimestamp(),
          'revisado': false,
        });
      } catch (e) {
        debugPrint("Error: $e");
      }
      await _armarYMostrarProducto(resultadoSeleccion, codigo);
    } else if (resultadoSeleccion == 'aporte_manual') {
      await _mostrarDialogoAporteComunitario(codigo);
    } else {
      _finalizarProcesando();
    }
  }

  // 🚀 APORTE COMUNITARIO DINÁMICO
  Future<void> _mostrarDialogoAporteComunitario(String codigo) async {
    _seguroProcesando?.cancel();
    TextEditingController reporteCtrl = TextEditingController();
    final Color cardColor = _esModoOscuro
        ? const Color(0xFF0F172A)
        : Colors.white;
    final Color bgColor = _esModoOscuro
        ? const Color(0xFF020617)
        : Colors.grey.shade100;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          top: 25,
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 25,
        ),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(_radioBordes),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: _colorSecundario.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.volunteer_activism_rounded,
                size: 40,
                color: _colorSecundario,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              '¡Aporte Comunitario!',
              style: GoogleFonts.getFont(
                _fuente,
                color: _colorTextoP,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '¿Cómo se llama este producto nuevo?',
              textAlign: TextAlign.center,
              style: GoogleFonts.getFont(
                _fuente,
                color: _colorTextoS,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 25),
            TextField(
              controller: reporteCtrl,
              textCapitalization: TextCapitalization.sentences,
              style: GoogleFonts.getFont(_fuente, color: _colorTextoP),
              decoration: InputDecoration(
                hintText: 'Ej: Galletas María 100g',
                hintStyle: GoogleFonts.getFont(_fuente, color: _colorTextoS),
                filled: true,
                fillColor: bgColor,
                prefixIcon: const Icon(Icons.edit_outlined, color: Colors.grey),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide(color: _colorPrimario, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 25),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.getFont(
                        _fuente,
                        color: _colorTextoS,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _colorPrimario,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          _estiloBotones == 'Square' ? 8 : 15,
                        ),
                      ),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: () async {
                      if (reporteCtrl.text.trim().isNotEmpty) {
                        await FirebaseFirestore.instance
                            .collection('reportes_codigos')
                            .add({
                              'codigo': codigo,
                              'nombre_sugerido': reporteCtrl.text.trim(),
                              'tipo': 'NUEVO_PRODUCTO',
                              'fecha': FieldValue.serverTimestamp(),
                              'revisado': false,
                            });
                        if (!context.mounted) return;
                        Navigator.pop(context);
                        _mostrarMensaje(
                          '¡Gracias por tu aporte!',
                          icono: Icons.favorite_rounded,
                        );
                      }
                    },
                    child: Text(
                      'Enviar Sugerencia',
                      style: GoogleFonts.getFont(
                        _fuente,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    _finalizarProcesando();
  }

  void _mostrarMensaje(String msj, {bool esError = false, IconData? icono}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              icono ?? (esError ? Icons.error_outline : Icons.info_outline),
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                msj,
                style: GoogleFonts.getFont(
                  _fuente,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: esError ? Colors.redAccent : _colorPrimario,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        margin: const EdgeInsets.all(15),
      ),
    );
  }

  // =========================================================================
  // 🚀 TRADUCTOR UNIVERSAL DE QR (LISTAS Y MAPAS) CORREGIDO
  // =========================================================================
  void _procesarListaQR(String jsonStr) async {
    try {
      var decoded = json.decode(jsonStr);
      int agregados = 0;

      // Escenario 1: El QR es una Lista [{"id": "abc", "c": 2}] o [{"id": "abc", "cantidad": 2}]
      if (decoded is List) {
        for (var item in decoded) {
          // Revisamos que tenga el 'id' y cualquiera de las dos formas de cantidad ('c' o 'cantidad')
          if (item is Map && item.containsKey('id')) {
            if (item.containsKey('c') || item.containsKey('cantidad')) {
              String id = item['id'].toString();
              // Tomamos el valor venga como 'c' o venga como 'cantidad'
              String cantString = (item['c'] ?? item['cantidad']).toString();
              double cant = double.tryParse(cantString) ?? 1.0;

              double cantActual = MemoriaApp.carrito[id] ?? 0.0;
              MemoriaApp.carrito[id] = cantActual + cant;
              agregados++;
            }
          }
        }
      }
      // Escenario 2: El QR es un Mapa {"id_producto": 2.0, "otro_id": 1}
      else if (decoded is Map) {
        decoded.forEach((key, value) {
          String id = key.toString();
          double cant = 1.0;

          if (value is Map) {
            if (value.containsKey('c')) {
              cant = double.tryParse(value['c'].toString()) ?? 1.0;
            } else if (value.containsKey('cantidad')) {
              cant = double.tryParse(value['cantidad'].toString()) ?? 1.0;
            }
          } else {
            cant = double.tryParse(value.toString()) ?? 1.0;
          }

          double cantActual = MemoriaApp.carrito[id] ?? 0.0;
          MemoriaApp.carrito[id] = cantActual + cant;
          agregados++;
        });
      }

      if (agregados > 0) {
        unawaited(MemoriaApp.guardar());
        _mostrarMensaje(
          '¡Se agregaron $agregados productos a tu canasta!',
          icono: Icons.shopping_basket,
        );
        Navigator.pop(context, true);
      } else {
        _mostrarMensaje(
          'El código QR no contiene productos válidos.',
          esError: true,
        );
        _finalizarProcesando();
      }
    } catch (e) {
      debugPrint("Error parseando QR: $e");
      _mostrarMensaje('Error al leer el formato del QR.', esError: true);
      _finalizarProcesando();
    }
  }

  // 🚀 LECTURA DESDE LA GALERÍA
  Future<void> _leerQRDesdeGaleria() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      final BarcodeCapture? capture = await _cameraController.analyzeImage(
        image.path,
      );

      if (capture != null && capture.barcodes.isNotEmpty) {
        final String code = capture.barcodes.first.rawValue ?? "";
        if (code.isNotEmpty) {
          _iniciarProcesando();
          _buscarProductoEnFirebase(code);
        }
      } else {
        _mostrarMensaje(
          'No se detectó ningún código QR en la imagen.',
          esError: true,
        );
      }
    }
  }

  // --- UI DEL ESCÁNER ---
  @override
  Widget build(BuildContext context) {
    final bool procesando = _isProcessing;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(
            controller: _cameraController,
            onDetect: (capture) {
              if (_isProcessing) return;
              final String code = capture.barcodes.first.rawValue ?? "";
              if (code.isNotEmpty) {
                _iniciarProcesando();
                _buscarProductoEnFirebase(code);
              }
            },
          ),

          Positioned.fill(
            child: ModernScannerOverlay(
              procesando: procesando,
              pulse: _pulseCtrl,
              colorAcento: _colorPrimario,
            ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _glassButton(
                    Icons.close_rounded,
                    () => Navigator.pop(context),
                  ),
                  Row(
                    children: [
                      _estadoInventarioChip(),
                      const SizedBox(width: 10),
                      _glassButton(
                        _isTorchOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        () async {
                          await _cameraController.toggleTorch();
                          setState(() => _isTorchOn = !_isTorchOn);
                        },
                      ),
                      const SizedBox(width: 12),
                      _glassButton(
                        Icons.photo_library_rounded,
                        _leerQRDesdeGaleria,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (procesando)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.35),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 54,
                      height: 54,
                      child: CircularProgressIndicator(
                        strokeWidth: 4,
                        valueColor: AlwaysStoppedAnimation(_colorPrimario),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Buscando producto…',
                      style: GoogleFonts.getFont(
                        _fuente,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: Column(
              children: [
                _pillInstruccion(),
                const SizedBox(height: 12),
                _badgeCarrito(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _estadoInventarioChip() {
    final listo = _inventarioListo || InventarioService.instance.listo;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: listo
                ? const Color(0xFF2E7D32).withValues(alpha: 0.55)
                : Colors.orange.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                listo ? Icons.inventory_2_rounded : Icons.flash_on_rounded,
                color: Colors.white,
                size: 14,
              ),
              const SizedBox(width: 6),
              Text(
                listo
                    ? 'Listo · ${InventarioService.instance.total}'
                    : 'Modo rápido',
                style: GoogleFonts.getFont(
                  _fuente,
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pillInstruccion() {
    // La cámara puede escanear aunque el inventario aún sincronice.
    final label = _isProcessing
        ? 'PROCESANDO…'
        : 'APUNTA AL CÓDIGO';
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 12),
          color: Colors.white.withValues(alpha: 0.12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isProcessing)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                ),
              Text(
                label,
                style: GoogleFonts.getFont(
                  _fuente,
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badgeCarrito() {
    final n = _itemsCarrito;
    if (n <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _colorPrimario,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: _colorPrimario.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shopping_basket_rounded, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Text(
            '$n en tu canasta',
            style: GoogleFonts.getFont(
              _fuente,
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ).animate(onComplete: (c) => c.forward());
  }

  Widget _glassButton(IconData icon, VoidCallback onTap) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white10),
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
        ),
      ),
    );
  }
}

// =============================================================
// 🎨 COMPONENTES VISUALES MODERNOS
// =============================================================

class ModernScannerOverlay extends StatelessWidget {
  final bool procesando;
  final Animation<double>? pulse;
  final Color colorAcento;

  const ModernScannerOverlay({
    super.key,
    this.procesando = false,
    this.pulse,
    this.colorAcento = const Color(0xFF2E7D32),
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.42)),
        ),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 280,
                height: 200,
                child: Stack(
                  children: [
                    ScannerCorners(
                      color: procesando ? Colors.white : colorAcento,
                      pulse: pulse,
                    ),
                    if (!procesando) const LaserLine(),
                    if (procesando)
                      Center(
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                          child: const CircularProgressIndicator(
                            strokeWidth: 4,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ScannerCorners extends StatelessWidget {
  final Color color;
  final Animation<double>? pulse;

  const ScannerCorners({
    super.key,
    this.color = Colors.white,
    this.pulse,
  });

  @override
  Widget build(BuildContext context) {
    const double size = 30;
    const double thickness = 4;
    final Color c = color;
    if (pulse == null) {
      return Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: _corner(top: true, left: true, s: size, t: thickness, c: c),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: _corner(top: true, left: false, s: size, t: thickness, c: c),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            child: _corner(top: false, left: true, s: size, t: thickness, c: c),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: _corner(top: false, left: false, s: size, t: thickness, c: c),
          ),
        ],
      );
    }
    final Animation<double> p = pulse!;
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) {
        final glow = p.value;
        return Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              child: _corner(top: true, left: true, s: size, t: thickness, c: c),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: _corner(top: true, left: false, s: size, t: thickness, c: c),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              child: _corner(top: false, left: true, s: size, t: thickness, c: c),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: _corner(top: false, left: false, s: size, t: thickness, c: c),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _GlowFramePainter(
                  color: c.withValues(alpha: 0.15 + glow * 0.35),
                  radius: 8,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _corner({
    required bool top,
    required bool left,
    required double s,
    required double t,
    required Color c,
  }) {
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        border: Border(
          top: top ? BorderSide(color: c, width: t) : BorderSide.none,
          bottom: !top ? BorderSide(color: c, width: t) : BorderSide.none,
          left: left ? BorderSide(color: c, width: t) : BorderSide.none,
          right: !left ? BorderSide(color: c, width: t) : BorderSide.none,
        ),
      ),
    );
  }
}

class _GlowFramePainter extends CustomPainter {
  final Color color;
  final double radius;

  _GlowFramePainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _GlowFramePainter old) =>
      old.color != color || old.radius != radius;
}

class LaserLine extends StatefulWidget {
  const LaserLine({super.key});
  @override
  State<LaserLine> createState() => _LaserLineState();
}

class _LaserLineState extends State<LaserLine>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        return Positioned(
          top: _ctrl.value * 190,
          left: 10,
          right: 10,
          child: Container(
            height: 3,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0),
                  Colors.white,
                  Colors.white.withValues(alpha: 0),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.5),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
