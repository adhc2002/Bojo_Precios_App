import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Producto {
  final String id;
  final String nombre;
  final double precio;
  final String unidad;
  final String imageUrl;
  final String categoria;
  final bool enExistencia;
  final bool seVendePorPeso;
  final List<String> codigosAdicionales;
  final List<Map<String, dynamic>> unidadesAlternas;
  final double stockVisible; // 🚀 NUEVO
  final double? paso; // Incremento configurable (ej: 0.25, 0.5, 1)

  Producto({
    required this.id,
    required this.nombre,
    required this.precio,
    required this.unidad,
    required this.imageUrl,
    required this.categoria,
    this.enExistencia = true,
    this.seVendePorPeso = false,
    this.codigosAdicionales = const [],
    this.unidadesAlternas = const [],
    this.stockVisible = 99999.0,
    this.paso,
  });

  /// Unidad a mostrar en UI (Kg, g, Und...).
  String get unidadVenta {
    final u = unidad.trim();
    if (u.isNotEmpty) return u;
    return seVendePorPeso ? 'Kg' : 'Und';
  }

  bool get esPorGramos {
    final u = unidad.toLowerCase().trim();
    return u == 'g' || u == 'gr' || u == 'gramo' || u == 'gramos';
  }

  bool get stockIlimitado => stockVisible >= 999;

  /// Incremento real al sumar/restar: el configurado o el default.
  double get pasoEfectivo {
    final p = paso;
    if (p != null && p > 0) return p;
    if (seVendePorPeso || esPorGramos) {
      return esPorGramos ? 50.0 : 0.5;
    }
    return 1.0;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nombre': nombre,
      'precio': precio,
      'unidad': unidad,
      'imageUrl': imageUrl,
      'categoria': categoria,
      'enExistencia': enExistencia,
      'seVendePorPeso': seVendePorPeso,
      'stockVisible': stockVisible,
      'codigos_adicionales': codigosAdicionales,
      'unidades_alternas': unidadesAlternas,
      if (paso != null) 'paso': paso,
    };
  }

  factory Producto.fromMap(Map<String, dynamic> map, {String? id}) {
    return Producto(
      id: id ?? map['id'] ?? '',
      nombre: map['nombre'] ?? '',
      precio: (map['precio'] ?? 0).toDouble(),
      unidad: map['unidad'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      categoria: map['categoria'] ?? 'OTROS',
      enExistencia: map['enExistencia'] ?? true,
      seVendePorPeso: map['seVendePorPeso'] ?? false,
      stockVisible: (map['stockVisible'] ?? 99999.0).toDouble(),
      codigosAdicionales: List<String>.from(map['codigos_adicionales'] ?? []),
      unidadesAlternas: map['unidades_alternas'] != null
          ? List<Map<String, dynamic>>.from(
              map['unidades_alternas'].map((e) => Map<String, dynamic>.from(e)),
            )
          : [],
      paso: (map['paso'] as num?)?.toDouble(),
    );
  }
}

/// Formatea cantidades sin cortar decimales (0.25, 0.5, 1, 2.5...).
String formatearCantidad(double cantidad) {
  final limpio = redondearCantidad(cantidad);
  if (limpio == 0) return '0';
  if (limpio == limpio.roundToDouble()) return limpio.toInt().toString();
  for (int decimales = 1; decimales <= 4; decimales++) {
    final texto = limpio.toStringAsFixed(decimales);
    final parseado = double.tryParse(texto);
    if (parseado != null && parseado == limpio) return texto;
  }
  return limpio.toStringAsFixed(2);
}

/// Evita errores de punto flotante al sumar pasos (0.25 + 0.25...).
double redondearCantidad(double cantidad) =>
    double.parse(cantidad.toStringAsFixed(4));

/// Resultado de disponibilidad de un producto en una sede.
class DisponibilidadProducto {
  final double stockVisible;
  final bool existeRealmente;

  const DisponibilidadProducto({
    required this.stockVisible,
    required this.existeRealmente,
  });
}

/// Calcula stock visible y disponibilidad real de un producto.
/// Prioridad del límite: `limite_individual` del producto ?? `limiteGlobal` del sistema.
DisponibilidadProducto calcularDisponibilidad({
  required Map<String, dynamic> data,
  required String sede,
  required double limiteGlobal,
}) {
  final bool encendidoManual = data['enExistencia'] ?? true;
  final String campoStock = 'stock_$sede';

  if (data.containsKey(campoStock)) {
    final double stockReal = ((data[campoStock] ?? 0) as num).toDouble();
    final num? limiteIndividual = data['limite_individual'];
    final double limiteAplicado =
        (limiteIndividual ?? limiteGlobal).toDouble();
    final double stockVisible = stockReal - limiteAplicado;
    return DisponibilidadProducto(
      stockVisible: stockVisible,
      existeRealmente: stockVisible > 0 && encendidoManual,
    );
  }

  return DisponibilidadProducto(
    stockVisible: 999,
    existeRealmente: encendidoManual,
  );
}

//MEMORIA GLOBAL
class MemoriaApp {
  static Map<String, double> carrito = {};
  static const String _key = 'carrito_activo_v1';

  static Future<void> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      carrito = decoded.map(
        (k, v) => MapEntry(k.toString(), ((v as num)).toDouble()),
      );
    } catch (_) {}
  }

  static Future<void> guardar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(carrito));
    } catch (_) {}
  }

  static Future<void> limpiar() async {
    carrito.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }
}
