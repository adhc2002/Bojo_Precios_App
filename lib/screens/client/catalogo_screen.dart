import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/producto.dart';
import '../../services/inventario_service.dart';
import '../shared/scanner_screen.dart';
import 'carrito_screen.dart';
import '/widgets/asistente_bojo_widget.dart';
import '../../widgets/catalogo/market_backdrop.dart';
import '../../widgets/catalogo/market_product_card.dart';
import '../../widgets/catalogo/market_status_bar.dart';
import '../../widgets/catalogo/market_empty_state.dart';
import '../../widgets/catalogo/budget_currency_card.dart';
import '../../widgets/catalogo/market_header_delegate.dart';
import '../../widgets/catalogo/presentation_selector.dart';
import 'sheets/cantidad_exacta_sheet.dart';

class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _espacioActivo = 'TODOS';
  Timer? _debounce;

  List<Producto> _productosCacheados = [];
  bool _estaCargandoInicialmente = true;
  bool _falloCarga = false;

  double _tasaDolar = 0.0;
  String _fechaExcel = 'Consultando...';
  Set<String> _favoritos = {};
  final Map<String, String> _presentacionActiva = {};
  double _presupuesto = 0.0;

  // Límite global de stock (num -> double: nunca 'int' con datos de Firestore)
  double _limiteStockGlobal = 5;
  // Sede actual del cliente
  String _sedeActual = 'sanare';

  // Cache de productos filtrados/ordenados
  List<Producto>? _productosVisiblesCache;
  List<String>? _listaEspaciosCache;

  // Variables de Tema Dinámico
  bool _esModoOscuro = false;
  Color _colorPrimario = const Color(0xFF2E7D32);
  Color _colorSecundario = const Color(0xFFEF6C00);

  @override
  void initState() {
    super.initState();
    unawaited(MemoriaApp.cargar());
    _cargarDatosLocales();
    _cargarFavoritos();
    _obtenerTasaDolarAPI();
    _verificarAvisoVisto();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _verificarAvisoVisto() async {
    // Tutorial movido a MarketOnboardingScreen
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('aviso_novedades_visto', true);
  }

  void _mostrarTipRapido() {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF2E7D32).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: Color(0xFF2E7D32),
                  size: 26,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '¿Cómo funciona?',
                style: GoogleFonts.philosopher(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Toca + para agregar productos a tu mercado.\n\nRevisa tu carrito arriba para ver el total estimado.',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'ENTENDIDO',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _cargarFavoritos() async {
    final prefs = await SharedPreferences.getInstance();
    _invalidarCacheFiltros();
    setState(
      () =>
          _favoritos = (prefs.getStringList('favoritos_mi_bojo') ?? []).toSet(),
    );
  }

  Future<void> _toggleFavorito(String id) async {
    final prefs = await SharedPreferences.getInstance();
    _invalidarCacheFiltros();
    setState(() {
      if (_favoritos.contains(id)) {
        _favoritos.remove(id);
      } else {
        _favoritos.add(id);
      }
    });
    await prefs.setStringList('favoritos_mi_bojo', _favoritos.toList());
  }

  Future<void> _obtenerTasaDolarAPI() async {
    try {
      final response = await http.get(
        Uri.parse('https://ve.dolarapi.com/v1/dolares/oficial'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() => _tasaDolar = (data['promedio'] ?? 0).toDouble());
        }
      }
    } catch (e) {
      debugPrint("Error Tasa API: $e");
    }
  }

  Future<void> _cargarDatosLocales() async {
    final prefs = await SharedPreferences.getInstance();
    _presupuesto = prefs.getDouble('mi_bojo_presupuesto') ?? 0.0;
    _fechaExcel =
        prefs.getString('fecha_actualizacion') ?? 'Esperando conexión...';
    _sedeActual = prefs.getString('sede_preferida') ?? 'sanare';
    _limiteStockGlobal = prefs.getDouble('limite_stock_global') ?? 5;

    // Intentar cargar productos desde cache local
    final String cacheKey = 'productos_cache_v2_$_sedeActual';
    final String? cacheJson = prefs.getString(cacheKey);
    if (cacheJson != null && cacheJson.isNotEmpty) {
      try {
        final List<dynamic> cacheList = json.decode(cacheJson);
        _productosCacheados = cacheList
            .map((e) => Producto.fromMap(e as Map<String, dynamic>))
            .toList();
        _estaCargandoInicialmente = false;
        setState(() {});
      } catch (e) {
        debugPrint('Error leyendo cache productos: $e');
      }
    }

    // Cargar desde Firestore en segundo plano
    _iniciarEscuchaSilenciosa();
  }

  Future<void> _cambiarSede(String nuevaSede) async {
    if (_sedeActual == nuevaSede) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sede_preferida', nuevaSede);

    MemoriaApp.carrito.clear();
    unawaited(MemoriaApp.guardar());
    InventarioService.instance.actualizarSede(nuevaSede);

    _invalidarCacheFiltros();
    setState(() {
      _sedeActual = nuevaSede;
      _estaCargandoInicialmente = true;
    });

    // Intentar cargar cache de la nueva sede
    final String cacheKey = 'productos_cache_v2_$nuevaSede';
    final String? cacheJson = prefs.getString(cacheKey);
    if (cacheJson != null && cacheJson.isNotEmpty) {
      try {
        final List<dynamic> cacheList = json.decode(cacheJson);
        _productosCacheados = cacheList
            .map((e) => Producto.fromMap(e as Map<String, dynamic>))
            .toList();
        _estaCargandoInicialmente = false;
        setState(() {});
      } catch (e) {
        debugPrint('Error leyendo cache sede $nuevaSede: $e');
      }
    }

    _iniciarEscuchaSilenciosa();
  }

  void _mostrarSelectorDeSede() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        decoration: BoxDecoration(
          color: _esModoOscuro ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Cambiar Sede',
              style: GoogleFonts.philosopher(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: _esModoOscuro ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Si cambias de sede, tu carrito actual se vaciará.',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: Icon(
                Icons.location_city,
                color: _sedeActual == 'sanare' ? _colorPrimario : Colors.grey,
              ),
              title: Text(
                'Sede Sanare',
                style: TextStyle(
                  fontWeight: _sedeActual == 'sanare'
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: _esModoOscuro ? Colors.white : Colors.black,
                ),
              ),
              trailing: _sedeActual == 'sanare'
                  ? Icon(Icons.check_circle, color: _colorPrimario)
                  : null,
              onTap: () {
                Navigator.pop(context);
                _cambiarSede('sanare');
              },
            ),
            ListTile(
              leading: Icon(
                Icons.landscape,
                color: _sedeActual == 'bojo' ? _colorSecundario : Colors.grey,
              ),
              title: Text(
                'Sede Bojó',
                style: TextStyle(
                  fontWeight: _sedeActual == 'bojo'
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: _esModoOscuro ? Colors.white : Colors.black,
                ),
              ),
              trailing: _sedeActual == 'bojo'
                  ? Icon(Icons.check_circle, color: _colorSecundario)
                  : null,
              onTap: () {
                Navigator.pop(context);
                _cambiarSede('bojo');
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _iniciarEscuchaSilenciosa() async {
    // 1) Cache de Firestore (best-effort): si falla o tarda, NO aborta la
    //    carga de red (antes un solo try/catch impedía llegar a la red).
    try {
      final results = await Future.wait<Object?>([
        FirebaseFirestore.instance
            .collection('configuracion')
            .doc('sistema')
            .get(const GetOptions(source: Source.cache))
            .timeout(const Duration(seconds: 4)),
        FirebaseFirestore.instance
            .collection('productos')
            .get(const GetOptions(source: Source.cache))
            .timeout(const Duration(seconds: 5)),
      ]).timeout(const Duration(seconds: 8));

      final configCache = results[0] as DocumentSnapshot?;
      final productosCache = results[1] as QuerySnapshot?;
      _aplicarConfig(configCache);
      if (productosCache != null && productosCache.docs.isNotEmpty) {
        final lista = _mapearProductos(productosCache);
        if (mounted) {
          _invalidarCacheFiltros();
          setState(() {
            _productosCacheados = lista;
            _estaCargandoInicialmente = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Cache Firestore no disponible: $e');
    }

    // 2) Red (fuente de verdad) con reintento automático
    for (int intento = 0; intento < 2; intento++) {
      if (intento > 0) {
        await Future.delayed(const Duration(seconds: 2));
      }
      if (!mounted) return;
      try {
        final red = await Future.wait([
          FirebaseFirestore.instance
              .collection('configuracion')
              .doc('sistema')
              .get()
              .timeout(const Duration(seconds: 15)),
          FirebaseFirestore.instance
              .collection('productos')
              .get()
              .timeout(const Duration(seconds: 20)),
        ]).timeout(const Duration(seconds: 25));

        _aplicarConfig(red[0] as DocumentSnapshot);
        final productosSnap = red[1] as QuerySnapshot;
        final nuevosProductos = _mapearProductos(productosSnap);

        if (mounted) {
          _invalidarCacheFiltros();
          setState(() {
            _productosCacheados = nuevosProductos;
            _estaCargandoInicialmente = false;
            _falloCarga = false;
          });
          _guardarCacheProductos(nuevosProductos);
        }
        unawaited(InventarioService.instance.cargar(forzar: true));
        return;
      } catch (e) {
        debugPrint('Error cargando productos (intento ${intento + 1}): $e');
      }
    }

    // Se agotaron los intentos: si no hay nada que mostrar, avisar al usuario
    if (mounted) {
      setState(() {
        _estaCargandoInicialmente = false;
        _falloCarga = _productosCacheados.isEmpty;
      });
    }
  }

  void _reintentarCarga() {
    setState(() {
      _falloCarga = false;
      _estaCargandoInicialmente = true;
    });
    _iniciarEscuchaSilenciosa();
  }

  void _aplicarConfig(DocumentSnapshot? configSnap) {
    if (configSnap == null || configSnap.data() == null) return;
    var data = configSnap.data() as Map<String, dynamic>;
    if (data.containsKey('tasa_dolar')) {
      _tasaDolar = (data['tasa_dolar'] ?? 0).toDouble();
    }
    if (data.containsKey('ultima_actualizacion_excel')) {
      _procesarYGuardarFecha(data['ultima_actualizacion_excel']);
    }
    if (data.containsKey('limite_stock_global')) {
      num limiteGlobalNum = data['limite_stock_global'] ?? 5;
      _limiteStockGlobal = limiteGlobalNum.toDouble();
      SharedPreferences.getInstance().then(
        (p) => p.setDouble('limite_stock_global', _limiteStockGlobal),
      );
    }
  }

  List<Producto> _mapearProductos(QuerySnapshot productosSnap) {
    return productosSnap.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final disp = calcularDisponibilidad(
        data: data,
        sede: _sedeActual,
        limiteGlobal: _limiteStockGlobal,
      );

      return Producto(
        id: doc.id,
        nombre: data['nombre'] ?? '',
        precio: ((data['precio'] ?? 0) as num).toDouble(),
        unidad: data['unidad'] ?? '',
        imageUrl: data['imageUrl'] ?? '',
        categoria: data['categoria'] ?? 'OTROS',
        enExistencia: disp.existeRealmente,
        seVendePorPeso: data['seVendePorPeso'] ?? false,
        stockVisible: disp.stockVisible,
        paso: (data['paso'] as num?)?.toDouble(),
        unidadesAlternas: data['unidades_alternas'] != null
            ? List<Map<String, dynamic>>.from(data['unidades_alternas'])
            : [],
        codigosAdicionales: List<String>.from(
          data['codigos_adicionales'] ?? const [],
        ),
        presentacionesCatalogo: data['presentaciones_catalogo'] is List
            ? List<Map<String, dynamic>>.from(
                (data['presentaciones_catalogo'] as List).map(
                  (item) => Map<String, dynamic>.from(item as Map),
                ),
              )
            : const [],
      );
    }).toList();
  }

  void _guardarCacheProductos(List<Producto> productos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String cacheKey = 'productos_cache_v2_$_sedeActual';
      final List<Map<String, dynamic>> jsonList = productos
          .map((p) => p.toMap())
          .toList();
      final String encoded = json.encode(jsonList);
      // Verificar que no exceda el limite de localStorage (~4.5MB seguro)
      if (encoded.length < 4 * 1024 * 1024) {
        await prefs.setString(cacheKey, encoded);
      } else {
        debugPrint('Cache productos demasiado grande: ${encoded.length} bytes');
      }
    } catch (e) {
      debugPrint('Error guardando cache productos: $e');
    }
  }

  void _procesarYGuardarFecha(dynamic data) async {
    String fechaFinal = '';
    if (data is Timestamp) {
      DateTime excelDate = data.toDate();
      String horaStr =
          "${excelDate.hour > 12 ? excelDate.hour - 12 : (excelDate.hour == 0 ? 12 : excelDate.hour)}:${excelDate.minute.toString().padLeft(2, '0')} ${excelDate.hour >= 12 ? 'PM' : 'AM'}";
      fechaFinal =
          "${excelDate.day.toString().padLeft(2, '0')}/${excelDate.month.toString().padLeft(2, '0')}/${excelDate.year} a las $horaStr";
    } else if (data is String) {
      fechaFinal = data;
    }

    if (fechaFinal.isNotEmpty && mounted) {
      setState(() => _fechaExcel = fechaFinal);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fecha_actualizacion', fechaFinal);
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _invalidarCacheFiltros();
      setState(() {
        _searchQuery = query.toLowerCase();
        if (_searchQuery.isNotEmpty) _espacioActivo = 'TODOS';
      });
    });
  }

  Map<String, dynamic> _presentacionElegida(Producto p) {
    final opciones = p.presentacionesDisponibles;
    final codigo = _presentacionActiva[p.id];
    return opciones.firstWhere(
      (opcion) => opcion['codigo']?.toString() == codigo,
      orElse: () => opciones.first,
    );
  }

  Future<void> _abrirCarruselPresentaciones(Producto p) async {
    final elegida = await seleccionarPresentacion(
      context: context,
      producto: p,
      codigoSeleccionado: _presentacionActiva[p.id],
    );
    final codigo = elegida?['codigo']?.toString();
    if (codigo == null || codigo.isEmpty || !mounted) return;
    setState(() => _presentacionActiva[p.id] = codigo);
  }

  Future<void> _sumarCantidad(Producto p) async {
    final presentacion = _presentacionElegida(p);
    final key = MemoriaApp.claveCarrito(
      p.id,
      presentacion['codigo'].toString(),
    );
    final actual = MemoriaApp.carrito[key] ?? 0.0;
    final propuesta = redondearCantidad(actual + p.pasoEfectivo);
    final totalPropuesto = MemoriaApp.cantidadProducto(p.id) + p.pasoEfectivo;
    if (p.stockIlimitado || totalPropuesto <= p.stockVisible) {
      setState(() => MemoriaApp.carrito[key] = propuesta);
      unawaited(MemoriaApp.guardar());
      HapticFeedback.selectionClick();
      return;
    }
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Solo quedan ${formatearCantidad(p.stockVisible)} ${p.unidadVenta} de ${p.nombre} en total.',
        ),
        backgroundColor: Colors.orange.shade800,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _restarCantidad(Producto p) {
    final code =
        _presentacionActiva[p.id] ??
        p.presentacionesDisponibles.first['codigo'].toString();
    final key = MemoriaApp.claveCarrito(p.id, code);
    final actual = MemoriaApp.carrito[key] ?? 0.0;
    if (actual <= 0) return;
    final next = redondearCantidad(actual - p.pasoEfectivo);
    setState(() {
      if (next <= 0) {
        MemoriaApp.carrito.remove(key);
      } else {
        MemoriaApp.carrito[key] = next;
      }
    });
    unawaited(MemoriaApp.guardar());
  }

  Future<void> _cantidadExacta(Producto p) async {
    final presentacion = _presentacionElegida(p);
    final key = MemoriaApp.claveCarrito(
      p.id,
      presentacion['codigo'].toString(),
    );
    await mostrarCantidadExactaSheet(
      context: context,
      p: p,
      cartKey: key,
      esModoOscuro: _esModoOscuro,
      colorPrimario: _colorPrimario,
      colorSecundario: _colorSecundario,
      tasaDolar: _tasaDolar,
      onCarritoChanged: (id, cantidad) {
        if (cantidad <= 0) {
          MemoriaApp.carrito.remove(id);
        } else {
          final totalOtro =
              MemoriaApp.cantidadProducto(p.id) - (MemoriaApp.carrito[id] ?? 0);
          if (!p.stockIlimitado && totalOtro + cantidad > p.stockVisible) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'La cantidad supera el inventario compartido disponible.',
                ),
              ),
            );
            return;
          }
          MemoriaApp.carrito[id] = redondearCantidad(cantidad);
        }
        unawaited(MemoriaApp.guardar());
        if (mounted) setState(() {});
      },
    );
  }

  // =======================================================================
  // 🧭 PANELES DE COMPRA — DISEÑO PROPIO MIBOJÓ
  // =======================================================================
  Future<void> _definirPresupuesto(
    Color bgColor,
    Color cardColor,
    Color textColor,
  ) async {
    final ctrl = TextEditingController();
    bool isDolar = true;
    double equivalente = 0.0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 10,
              right: 10,
              bottom: MediaQuery.of(context).viewInsets.bottom + 10,
            ),
            child: StatefulBuilder(
              builder: (context, setModalState) {
                final keyboardOpen =
                    MediaQuery.of(context).viewInsets.bottom > 0;

                return Container(
                  constraints: BoxConstraints(
                    maxWidth: 520,
                    maxHeight:
                        MediaQuery.of(context).size.height *
                        (keyboardOpen ? 0.72 : 0.62),
                  ),
                  decoration: BoxDecoration(
                    color: _esModoOscuro
                        ? const Color(0xFF111A14)
                        : const Color(0xFFFFFEF9),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: _colorSecundario.withValues(alpha: 0.16),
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
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ─────────────────────────────────────────────
                      // CABECERA
                      // ─────────────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 12, 8),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: _colorSecundario.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.account_balance_wallet_rounded,
                                color: _colorSecundario,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MI LÍMITE DE COMPRA',
                                    style: GoogleFonts.dmSans(
                                      color: _colorSecundario,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _presupuesto > 0
                                        ? 'Ajustar presupuesto'
                                        : 'Definir presupuesto',
                                    style: GoogleFonts.dmSans(
                                      color: textColor,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color:
                                      (_esModoOscuro
                                              ? Colors.white
                                              : Colors.black)
                                          .withValues(alpha: 0.06),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: textColor,
                                  size: 17,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      Divider(
                        height: 1,
                        color: _esModoOscuro
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.06),
                      ),

                      // ─────────────────────────────────────────────
                      // CONTENIDO
                      // ─────────────────────────────────────────────
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '¿Con cuánto quieres armar tu canasta?',
                                style: GoogleFonts.dmSans(
                                  color: textColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),

                              const SizedBox(height: 10),

                              // MONEDA
                              Row(
                                children: [
                                  Expanded(
                                    child: BudgetCurrencyCard(
                                      active: isDolar,
                                      title: 'DÓLARES',
                                      subtitle: 'USD',
                                      color: _colorSecundario,
                                      onTap: () {
                                        setModalState(() {
                                          isDolar = true;
                                          ctrl.clear();
                                          equivalente = 0;
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: BudgetCurrencyCard(
                                      active: !isDolar,
                                      title: 'BOLÍVARES',
                                      subtitle: 'BS',
                                      color: _colorSecundario,
                                      onTap: () {
                                        setModalState(() {
                                          isDolar = false;
                                          ctrl.clear();
                                          equivalente = 0;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 12),

                              // CAMPO PRINCIPAL
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: _colorSecundario.withValues(
                                      alpha: 0.16,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'MONTO DISPONIBLE',
                                      style: GoogleFonts.dmSans(
                                        color: widgetColorMuted(_esModoOscuro),
                                        fontSize: 8,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Text(
                                          isDolar ? '\$' : 'Bs.',
                                          style: GoogleFonts.dmSans(
                                            color: _colorSecundario,
                                            fontSize: 26,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextField(
                                            controller: ctrl,
                                            autofocus: true,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            textInputAction:
                                                TextInputAction.done,
                                            onChanged: (value) {
                                              final num =
                                                  double.tryParse(value) ?? 0;

                                              setModalState(() {
                                                equivalente = isDolar
                                                    ? num * _tasaDolar
                                                    : (_tasaDolar > 0
                                                          ? num / _tasaDolar
                                                          : 0);
                                              });
                                            },
                                            style: GoogleFonts.dmSans(
                                              color: textColor,
                                              fontSize: 32,
                                              fontWeight: FontWeight.w900,
                                            ),
                                            decoration: InputDecoration(
                                              hintText: '0.00',
                                              hintStyle: GoogleFonts.dmSans(
                                                color: widgetColorMuted(
                                                  _esModoOscuro,
                                                ).withValues(alpha: 0.30),
                                                fontSize: 30,
                                                fontWeight: FontWeight.w700,
                                              ),
                                              border: InputBorder.none,
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              if (equivalente > 0) ...[
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _colorPrimario.withValues(
                                      alpha: 0.07,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.sync_alt_rounded,
                                        color: _colorPrimario,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          isDolar
                                              ? 'Bs. ${equivalente.toStringAsFixed(2)}'
                                              : '\$${equivalente.toStringAsFixed(2)} USD',
                                          style: GoogleFonts.dmSans(
                                            color: _colorPrimario,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _tasaDolar > 0
                                            ? 'BCV ${_tasaDolar.toStringAsFixed(2)}'
                                            : 'BCV ---',
                                        style: GoogleFonts.dmSans(
                                          color: widgetColorMuted(
                                            _esModoOscuro,
                                          ),
                                          fontSize: 8,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // ─────────────────────────────────────────────
                      // ACCIONES FIJAS
                      // ─────────────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                        child: Row(
                          children: [
                            if (_presupuesto > 0) ...[
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () async {
                                  final prefs =
                                      await SharedPreferences.getInstance();

                                  await prefs.setDouble(
                                    'mi_bojo_presupuesto',
                                    0,
                                  );

                                  setState(() => _presupuesto = 0);

                                  if (!context.mounted) return;
                                  Navigator.of(context).pop();
                                },
                                child: Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.20,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () async {
                                  final ingresado = double.tryParse(
                                    ctrl.text.trim(),
                                  );

                                  if (ingresado == null || ingresado <= 0) {
                                    return;
                                  }

                                  final double nuevoPresupuesto = isDolar
                                      ? ingresado
                                      : (_tasaDolar > 0
                                            ? ingresado / _tasaDolar
                                            : 0.0);

                                  if (nuevoPresupuesto <= 0) return;

                                  final prefs =
                                      await SharedPreferences.getInstance();

                                  await prefs.setDouble(
                                    'mi_bojo_presupuesto',
                                    nuevoPresupuesto,
                                  );

                                  setState(() {
                                    _presupuesto = nuevoPresupuesto;
                                  });

                                  if (!context.mounted) return;
                                  Navigator.of(context).pop();
                                },
                                child: Container(
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: _colorPrimario,
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _presupuesto > 0
                                        ? 'GUARDAR CAMBIO'
                                        : 'DEFINIR MI LÍMITE',
                                    style: GoogleFonts.dmSans(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: .8,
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

    ctrl.dispose();
  }

  Color widgetColorMuted(bool dark) =>
      dark ? Colors.white54 : const Color(0xFF727970);

  double get _totalLlevadoDolares {
    if (_tasaDolar <= 0 || MemoriaApp.carrito.isEmpty) return 0.0;
    final Map<String, double> precioMap = {
      for (var p in _productosCacheados) p.id: p.precio,
    };
    double totalBs = 0.0;
    MemoriaApp.carrito.forEach((id, cantidad) {
      final precio = precioMap[MemoriaApp.productoIdDeClave(id)];
      if (precio != null) totalBs += (precio * cantidad);
    });
    return totalBs / _tasaDolar;
  }

  void _invalidarCacheFiltros() {
    _productosVisiblesCache = null;
    _listaEspaciosCache = null;
  }

  @override
  Widget build(BuildContext context) {
    // Cargar tema desde la última config conocida
    final Color background = _esModoOscuro
        ? const Color(0xFF0D1510)
        : const Color(0xFFF7F5EF);
    final Color surface = _esModoOscuro
        ? const Color(0xFF152019)
        : Colors.white;
    final Color textColor = _esModoOscuro
        ? const Color(0xFFF3F7F1)
        : const Color(0xFF142018);
    final Color muted = _esModoOscuro
        ? Colors.white54
        : const Color(0xFF737B74);

    if (_estaCargandoInicialmente && _productosCacheados.isEmpty) {
      return Scaffold(
        backgroundColor: background,
        body: Center(child: CircularProgressIndicator(color: _colorPrimario)),
      );
    }

    if (_falloCarga && _productosCacheados.isEmpty) {
      return Scaffold(
        backgroundColor: background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.wifi_off_rounded, size: 56, color: muted),
                const SizedBox(height: 16),
                Text(
                  'No pudimos cargar el catálogo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Revisa tu conexión a internet e intenta de nuevo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _colorPrimario,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _reintentarCarga,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'REINTENTAR',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_productosVisiblesCache == null) {
      _productosVisiblesCache =
          _productosCacheados.where((p) {
            final coincideTexto =
                _searchQuery.isEmpty ||
                p.nombre.toLowerCase().contains(_searchQuery);
            final coincideFiltro = switch (_espacioActivo) {
              'TODOS' => true,
              'FAVORITOS' => _favoritos.contains(p.id),
              _ => p.categoria.trim().toUpperCase() == _espacioActivo,
            };
            return p.enExistencia && coincideTexto && coincideFiltro;
          }).toList()..sort(
            (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
          );
    }
    final productosVisibles = _productosVisiblesCache!;

    if (_listaEspaciosCache == null) {
      final categoriasSet = <String>{'TODOS'};
      for (final p in _productosCacheados) {
        if (p.enExistencia && p.categoria.trim().isNotEmpty) {
          categoriasSet.add(p.categoria.trim().toUpperCase());
        }
      }
      final tmp = categoriasSet.toList()..sort();
      tmp.remove('TODOS');
      tmp.insert(0, 'TODOS');
      tmp.insert(1, 'FAVORITOS');
      _listaEspaciosCache = tmp;
    }
    final listaEspacios = _listaEspaciosCache!;

    final totalCarrito = MemoriaApp.carrito.length;
    final gastado = _totalLlevadoDolares;
    final tituloSeccion = _espacioActivo == 'TODOS'
        ? 'La plaza de hoy'
        : _espacioActivo == 'FAVORITOS'
        ? 'Lo que te gusta'
        : _espacioActivo[0] + _espacioActivo.substring(1).toLowerCase();

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          Positioned.fill(
            child: MarketBackdrop(
              primary: _colorPrimario,
              secondary: _colorSecundario,
              dark: _esModoOscuro,
            ),
          ),
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: MarketHeaderDelegate(
                    bgColor: background,
                    surface: surface,
                    textColor: textColor,
                    muted: muted,
                    primary: _colorPrimario,
                    secondary: _colorSecundario,
                    searchCtrl: _searchCtrl,
                    searchQuery: _searchQuery,
                    onSearchChanged: _onSearchChanged,
                    onClearSearch: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                    onScannerTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ScannerScreen(),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
                    onHelpTap: _mostrarTipRapido,
                    sedeActual: _sedeActual,
                    onCambiarSede: _mostrarSelectorDeSede,
                    tasaDolar: _tasaDolar,
                    fechaExcel: _fechaExcel,
                    carritoCount: totalCarrito,
                    presupuesto: _presupuesto,
                    gastadoDolares: gastado,
                    tituloSeccion: tituloSeccion,
                    totalProductos: productosVisibles.length,
                    listaEspacios: listaEspacios,
                    espacioActivo: _espacioActivo,
                    filterLabel: _filterLabel,
                    onFilterTap: (espacio) {
                      _invalidarCacheFiltros();
                      setState(() {
                        _espacioActivo = espacio;
                        _searchCtrl.clear();
                        _searchQuery = '';
                      });
                    },
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 10)),
                if (productosVisibles.isEmpty)
                  SliverToBoxAdapter(
                    child: MarketEmptyState(
                      textColor: textColor,
                      muted: muted,
                      primary: _colorPrimario,
                      searchActive: _searchQuery.isNotEmpty,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 180),
                    sliver: Builder(
                      builder: (context) {
                        // 🖼️ La imagen SIEMPRE es un cuadrado perfecto:
                        // se calcula el ancho real de cada columna (3
                        // columnas, con el padding y los espacios ya
                        // descontados) y se usa ese mismo valor como
                        // alto de la miniatura. Así, sin importar el
                        // tamaño de pantalla, la foto nunca se estira,
                        // se recorta feo ni se "rompe".
                        const double kPaddingHorizontal = 32; // 16 + 16
                        const double kCrossSpacing = 18;
                        const double kColumnas = 3;
                        const double kAltoFicha = 112;
                        final double anchoDisponible =
                            MediaQuery.of(context).size.width -
                            kPaddingHorizontal -
                            (kCrossSpacing * (kColumnas - 1));
                        final double anchoColumna = anchoDisponible / kColumnas;
                        final double altoCelda = anchoColumna + kAltoFicha;

                        return SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: kColumnas.toInt(),
                                mainAxisExtent: altoCelda,
                                crossAxisSpacing: kCrossSpacing,
                                mainAxisSpacing: 26,
                              ),
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final p = productosVisibles[index];
                            return MarketProductCard(
                              producto: p,
                              presentacionActiva: _presentacionActiva[p.id],
                              cantidad: MemoriaApp.cantidadProducto(p.id),
                              esFavorito: _favoritos.contains(p.id),
                              surface: surface,
                              textColor: textColor,
                              muted: muted,
                              primary: _colorPrimario,
                              secondary: _colorSecundario,
                              dark: _esModoOscuro,
                              tasaDolar: _tasaDolar,
                              alterno: index.isEven,
                              onSumar: () => _sumarCantidad(p),
                              onRestar: () => _restarCantidad(p),
                              onTapExacto: () => _cantidadExacta(p),
                              onToggleFavorito: () => _toggleFavorito(p.id),
                              onTapPresentacion: () =>
                                  _abrirCarruselPresentaciones(p),
                            );
                          }, childCount: productosVisibles.length),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: MarketStatusBar(
              primary: _colorPrimario,
              secondary: _colorSecundario,
              surface: surface,
              textColor: textColor,
              muted: muted,
              dark: _esModoOscuro,
              items: totalCarrito,
              spent: gastado,
              budget: _presupuesto,
              onOpenCart: () async {
                if (MemoriaApp.carrito.isEmpty) return;
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CarritoScreen(
                      carritoOriginal: MemoriaApp.carrito,
                      inventarioCompleto: _productosCacheados,
                      presupuesto: _presupuesto,
                      gastadoDolares: _totalLlevadoDolares,
                    ),
                  ),
                );
                if (mounted) setState(() {});
              },
            ),
          ),
          AsistenteBojoWidget(
            presupuesto: _presupuesto,
            gastado: _totalLlevadoDolares,
            tasaDolar: _tasaDolar,
            itemsEnCarrito: MemoriaApp.carrito.length,
            inventario: _productosCacheados,
            carritoActivo: MemoriaApp.carrito,
            esModoOscuro: _esModoOscuro,
            colorPrimario: _colorPrimario,
            colorSecundario: _colorSecundario,
            colorTextoP: textColor,
            colorTextoS: muted,
            fuente: 'DM Sans',
            onTapPresupuesto: () =>
                _definirPresupuesto(background, surface, textColor),
            onVerCarrito: () async {
              if (MemoriaApp.carrito.isEmpty) return;
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CarritoScreen(
                    carritoOriginal: MemoriaApp.carrito,
                    inventarioCompleto: _productosCacheados,
                    presupuesto: _presupuesto,
                    gastadoDolares: _totalLlevadoDolares,
                  ),
                ),
              );
              if (mounted) setState(() {});
            },
            onModificarCarrito: (idProducto, cantidad) {
              setState(() {
                final actual = MemoriaApp.carrito[idProducto] ?? 0.0;
                final nuevaCant = redondearCantidad(actual + cantidad);
                if (nuevaCant <= 0) {
                  MemoriaApp.carrito.remove(idProducto);
                } else {
                  MemoriaApp.carrito[idProducto] = nuevaCant;
                }
              });
            },
          ),
        ],
      ),
    );
  }

  String _filterLabel(String value) {
    switch (value) {
      case 'TODOS':
        return 'Todo';
      case 'FAVORITOS':
        return '♥ Guardados';
      default:
        return value[0] + value.substring(1).toLowerCase();
    }
  }
}
