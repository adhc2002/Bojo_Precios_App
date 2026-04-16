// lib/models/producto.dart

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
  });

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
      'codigos_adicionales': codigosAdicionales,
      'unidades_alternas': unidadesAlternas, 
    };
  }

  factory Producto.fromMap(Map<String, dynamic> map, String id) {
    return Producto(
      id: id,
      nombre: map['nombre'] ?? '',
      precio: (map['precio'] ?? 0).toDouble(),
      unidad: map['unidad'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      categoria: map['categoria'] ?? 'OTROS',
      enExistencia: map['enExistencia'] ?? true,
      seVendePorPeso: map['seVendePorPeso'] ?? false,
      codigosAdicionales: List<String>.from(map['codigos_adicionales'] ?? []),
      unidadesAlternas: map['unidades_alternas'] != null 
          ? List<Map<String, dynamic>>.from(map['unidades_alternas'].map((e) => Map<String, dynamic>.from(e))) 
          : [],
    );
  }
}

//MEMORIA GLOBAL
class MemoriaApp {
  static Map<String, double> carrito = {};
}