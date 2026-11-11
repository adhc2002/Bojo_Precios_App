import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/producto.dart';

/// Caché compartida de productos con búsqueda O(1) por ID y código.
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
  DateTime? _ultimaCargaRed;
  Future<bool>? _enCarga;
  Timer? _refrescoTimer;
  bool _recargando = false;

  // Última versión del catálogo publicada por la sincronización.
  // Si coincide con la que tenemos cargada, no hace falta releer `productos`.
  String? _versionLocal;

  static const String _kVersionPrefBase = 'catalogo_version';
  static const Duration _kIntervaloChequeo = Duration(minutes: 5);
  static const Duration _kFallbackRecarga = Duration(minutes: 15);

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
      final resultados = await Future.wait<Object?>([
        FirebaseFirestore.instance
            .collection('configuracion')
            .doc('sistema')
            .get()
            .timeout(const Duration(seconds: 8)),
        FirebaseFirestore.instance
            .collection('configuracion')
            .doc('catalogo_sync')
            .get()
            .timeout(const Duration(seconds: 8)),
      ]).timeout(const Duration(seconds: 12));

      final configSnap =
          resultados[0] as DocumentSnapshot<Map<String, dynamic>>;
      final versionSnap =
          resultados[1] as DocumentSnapshot<Map<String, dynamic>>;

      final configData = configSnap.data();
      if (configData != null && configData.containsKey('limite_stock_global')) {
        _limiteGlobal = ((configData['limite_stock_global'] ?? 5) as num)
            .toDouble();
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setDouble('limite_stock_global', _limiteGlobal);
        } catch (_) {}
      }

      final prefs = await SharedPreferences.getInstance();
      final dataVersion = versionSnap.exists ? versionSnap.data() : null;
      final versionRemota = dataVersion != null
          ? dataVersion['version']?.toString()
          : null;
      final versionGuardada = prefs.getString('${_kVersionPrefBase}_$_sede');
      _versionLocal = versionGuardada;

      if (!listo) await _cargarDesdePrefs();

      final alDia =
          versionRemota != null && versionGuardada == versionRemota && listo;

      if (alDia) {
        // La sincronización no cambió el catálogo desde la última carga:
        // servimos la caché local sin releer toda la colección.
        _versionLocal = versionRemota;
      } else {
        // Caché local del dispositivo (cero lecturas): respuesta inmediata.
        if (!listo) await _cargarDesdeFirestoreCache();
        if (listo) {
          unawaited(_recargarDesdeRed(versionRemota));
        } else {
          await _recargarDesdeRed(versionRemota);
        }
      }

      _programarRefresco();
      return listo;
    } catch (_) {
      await _cargarDesdePrefs();
      _programarRefresco();
      return listo;
    }
  }

  /// Caché local de Firestore: no genera lecturas facturables.
  Future<void> _cargarDesdeFirestoreCache() async {
    try {
      final cache = await FirebaseFirestore.instance
          .collection('productos')
          .get(const GetOptions(source: Source.cache))
          .timeout(const Duration(seconds: 4));
      if (cache.docs.isNotEmpty) _aplicarSnapshot(cache);
    } catch (_) {}
  }

  /// Recarga `productos` desde la red y guarda la versión asociada.
  Future<void> _recargarDesdeRed(String? version) async {
    if (_recargando) return;
    _recargando = true;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('productos')
          .get()
          .timeout(const Duration(seconds: 15));
      if (snap.docs.isNotEmpty) {
        _aplicarSnapshot(snap);
        await _guardarEnPrefs(snap);
        _ultimaCargaRed = DateTime.now();
        if (version != null) {
          _versionLocal = version;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('${_kVersionPrefBase}_$_sede', version);
          } catch (_) {}
        }
      }
    } catch (_) {
      if (!listo) await _cargarDesdePrefs();
    } finally {
      _recargando = false;
    }
  }

  /// Compara solo el documento de versión de sincronización (una lectura).
  /// Si el catálogo cambió, recarga; si aún no hay versión publicada,
  /// recarga todo como máximo cada 15 minutos.
  Future<void> _chequearVersion() async {
    if (_recargando) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('configuracion')
          .doc('catalogo_sync')
          .get()
          .timeout(const Duration(seconds: 8));

      if (snap.exists) {
        final version = snap.data()?['version']?.toString();
        if (version != null && version != _versionLocal) {
          await _recargarDesdeRed(version);
        }
        return;
      }

      final sinVersion =
          _ultimaCargaRed == null ||
          DateTime.now().difference(_ultimaCargaRed!) >= _kFallbackRecarga;
      if (sinVersion) await _recargarDesdeRed(null);
    } catch (_) {}
  }

  void _programarRefresco() {
    _refrescoTimer?.cancel();
    _refrescoTimer = Timer.periodic(_kIntervaloChequeo, (_) {
      unawaited(_chequearVersion());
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
        presentacionesCatalogo: data['presentaciones_catalogo'] is List
            ? List<Map<String, dynamic>>.from(
                (data['presentaciones_catalogo'] as List).map(
                  (item) => Map<String, dynamic>.from(item as Map),
                ),
              )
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

  Future<void> _guardarEnPrefs(QuerySnapshot<Map<String, dynamic>> snap) async {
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
          'presentaciones_catalogo': data['presentaciones_catalogo'] ?? [],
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
