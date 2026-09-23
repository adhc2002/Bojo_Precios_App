import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/producto.dart';

/// Caché compartida de productos con lookup O(1) por id y código.
/// Evita re-descargar el inventario en cada escaneo y acelera web/iOS.
class InventarioService {
  InventarioService._();

  static final InventarioService instance = InventarioService._();

  final List<Producto> productos = [];
  final Map<String, Producto> porId = {};
  final Map<String, Producto> porCodigo = {};

  String _sede = 'sanare';
  double _limiteGlobal = 5;
  DateTime? _ultimaCarga;
  Future<bool>? _enCarga;
  Timer? _refrescoTimer;

  String get sede => _sede;
  double get limiteGlobal => _limiteGlobal;
  bool get listo => productos.isNotEmpty;
  int get total => productos.length;
  List<Producto> get lista => List.unmodifiable(productos);

  Future<void> cargarConfigBase() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _sede = prefs.getString('sede_preferida') ?? _sede;
      _limiteGlobal = prefs.getDouble('limite_stock_global') ?? _limiteGlobal;
    } catch (_) {}
  }

  Future<bool> cargar({
    bool forzar = false,
    Duration maxAge = const Duration(minutes: 3),
  }) async {
    if (!forzar &&
        listo &&
        _ultimaCarga != null &&
        DateTime.now().difference(_ultimaCarga!) < maxAge) {
      return true;
    }

    if (_enCarga != null) return _enCarga!;

    _enCarga = _cargarInterno();
    try {
      return await _enCarga!;
    } finally {
      _enCarga = null;
    }
  }

  Future<bool> _cargarInterno() async {
    await cargarConfigBase();

    try {
      final results = await Future.wait<Object?>([
        FirebaseFirestore.instance
            .collection('configuracion')
            .doc('sistema')
            .get()
            .timeout(const Duration(seconds: 8)),
        _getProductosCacheFirst(),
      ]).timeout(const Duration(seconds: 14));

      final configSnap = results[0] as DocumentSnapshot<Map<String, dynamic>>?;
      final productosSnap = results[1] as QuerySnapshot<Map<String, dynamic>>?;

      final configData = configSnap?.data();
      if (configData != null && configData.containsKey('limite_stock_global')) {
        _limiteGlobal =
            ((configData['limite_stock_global'] ?? 5) as num).toDouble();
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setDouble('limite_stock_global', _limiteGlobal);
        } catch (_) {}
      }

      if (productosSnap != null) {
        _aplicarSnapshot(productosSnap);
        await _guardarEnPrefs(productosSnap);
      }

      if (!listo) await _cargarDesdePrefs();

      _programarRefresco();
      return listo;
    } catch (_) {
      await _cargarDesdePrefs();
      _programarRefresco();
      return listo;
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _getProductosCacheFirst() async {
    final col = FirebaseFirestore.instance.collection('productos');
    try {
      final cache = await col
          .get(const GetOptions(source: Source.cache))
          .timeout(const Duration(seconds: 4));
      if (cache.docs.isNotEmpty) {
        unawaited(
          col
              .get()
              .timeout(const Duration(seconds: 12))
              .then((red) {
                if (red.docs.isNotEmpty) {
                  _aplicarSnapshot(red);
                  _guardarEnPrefs(red);
                }
              })
              .catchError((_) {}),
        );
        return cache;
      }
    } catch (_) {}
    return col.get().timeout(const Duration(seconds: 12));
  }

  void _programarRefresco() {
    _refrescoTimer?.cancel();
    _refrescoTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      unawaited(cargar(forzar: true, maxAge: Duration.zero));
    });
  }

  void _aplicarSnapshot(QuerySnapshot<Map<String, dynamic>> snap) {
    productos.clear();
    porId.clear();
    porCodigo.clear();

    for (final doc in snap.docs) {
      final data = doc.data();
      final disp = calcularDisponibilidad(
        data: data,
        sede: _sede,
        limiteGlobal: _limiteGlobal,
      );
      final p = Producto(
        id: doc.id,
        nombre: data['nombre'] ?? 'Desconocido',
        precio: ((data['precio'] ?? 0) as num).toDouble(),
        unidad: data['unidad'] ?? 'Und',
        imageUrl: data['imageUrl'] ?? '',
        categoria: data['categoria'] ?? 'OTROS',
        enExistencia: disp.existeRealmente,
        seVendePorPeso: data['seVendePorPeso'] ?? false,
        stockVisible: disp.stockVisible,
        paso: (data['paso'] as num?)?.toDouble(),
        codigosAdicionales: data['codigos_adicionales'] != null
            ? List<String>.from(data['codigos_adicionales'])
            : const [],
        unidadesAlternas: data['unidades_alternas'] != null
            ? List<Map<String, dynamic>>.from(data['unidades_alternas'])
            : const [],
      );
      _indexar(p);
    }

    _ultimaCarga = DateTime.now();
  }

  void _indexar(Producto p) {
    productos.add(p);
    porId[p.id] = p;
    for (final c in p.codigosAdicionales) {
      if (c.isNotEmpty) porCodigo[c] = p;
    }
  }

  Future<void> _guardarEnPrefs(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = snap.docs.map((d) {
        final data = d.data();
        final disp = calcularDisponibilidad(
          data: data,
          sede: _sede,
          limiteGlobal: _limiteGlobal,
        );
        return {
          'id': d.id,
          'nombre': data['nombre'] ?? '',
          'precio': ((data['precio'] ?? 0) as num).toDouble(),
          'unidad': data['unidad'] ?? '',
          'imageUrl': data['imageUrl'] ?? '',
          'categoria': data['categoria'] ?? 'OTROS',
          'enExistencia': disp.existeRealmente,
          'seVendePorPeso': data['seVendePorPeso'] ?? false,
          'stockVisible': disp.stockVisible,
          'codigos_adicionales': data['codigos_adicionales'] ?? [],
          'unidades_alternas': data['unidades_alternas'] ?? [],
          if (data['paso'] != null) 'paso': data['paso'],
        };
      }).toList();

      final encoded = jsonEncode(list);
      if (encoded.length < 4 * 1024 * 1024) {
        await prefs.setString('productos_cache_v2_$_sede', encoded);
      }
    } catch (_) {}
  }

  Future<void> _cargarDesdePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _sede = prefs.getString('sede_preferida') ?? _sede;
      _limiteGlobal = prefs.getDouble('limite_stock_global') ?? _limiteGlobal;
      final raw = prefs.getString('productos_cache_v2_$_sede');
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      productos.clear();
      porId.clear();
      porCodigo.clear();
      for (final item in decoded) {
        if (item is Map) {
          _indexar(Producto.fromMap(Map<String, dynamic>.from(item)));
        }
      }
      _ultimaCarga = DateTime.now();
    } catch (_) {}
  }

  Producto? buscar(String codigo) {
    if (codigo.isEmpty) return null;
    return porId[codigo] ?? porCodigo[codigo];
  }

  void actualizarSede(String sede) {
    if (_sede == sede) return;
    _sede = sede;
    _ultimaCarga = null;
    productos.clear();
    porId.clear();
    porCodigo.clear();
    unawaited(cargar(forzar: true));
  }

  void invalidar() {
    _ultimaCarga = null;
  }

  void dispose() {
    _refrescoTimer?.cancel();
  }
}
