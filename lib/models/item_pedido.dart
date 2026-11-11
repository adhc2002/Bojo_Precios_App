import 'package:cloud_firestore/cloud_firestore.dart';

class ItemPedido {
  final String productoId;
  final String nombre;
  final String? imagen;
  final double cantidad;
  final double precioBs;
  final String? presentacionCodigo;
  final String? presentacionNombre;
  final List<Map<String, dynamic>> presentacionesDisponibles;
  String estado; // pendiente, preparado, faltante
  double cantidadPreparada;
  String? motivoFaltante;
  double? montoReembolso;
  String incidenciaEstado;
  bool incidenciaNotificada;
  String? motivoIncidencia;
  Map<String, dynamic>? propuestaSustitucion;
  String? respuestaCliente;

  ItemPedido({
    required this.productoId,
    required this.nombre,
    this.imagen,
    required this.cantidad,
    required this.precioBs,
    this.presentacionCodigo,
    this.presentacionNombre,
    this.presentacionesDisponibles = const [],
    this.estado = 'pendiente',
    this.cantidadPreparada = 0,
    this.motivoFaltante,
    this.montoReembolso,
    this.incidenciaEstado = 'ninguna',
    this.incidenciaNotificada = false,
    this.motivoIncidencia,
    this.propuestaSustitucion,
    this.respuestaCliente,
  });

  double get subtotalBs => cantidad * precioBs;

  Map<String, dynamic> toMap() {
    return {
      'producto_id': productoId,
      'nombre': nombre,
      'imagen': imagen,
      'cantidad': cantidad,
      'precio_bs': precioBs,
      'presentacion_codigo': presentacionCodigo,
      'presentacion_nombre': presentacionNombre,
      'presentaciones_disponibles': presentacionesDisponibles,
      'estado': estado,
      'cantidad_preparada': cantidadPreparada,
      'motivo_faltante': motivoFaltante,
      'monto_reembolso': montoReembolso,
      'incidencia_estado': incidenciaEstado,
      'incidencia_notificada': incidenciaNotificada,
      'motivo_incidencia': motivoIncidencia,
      'propuesta_sustitucion': propuestaSustitucion,
      'respuesta_cliente': respuestaCliente,
    };
  }

  factory ItemPedido.fromMap(Map<String, dynamic> map) {
    return ItemPedido(
      productoId: map['producto_id'] ?? '',
      nombre: map['nombre'] ?? '',
      imagen: map['imagen'],
      cantidad: (map['cantidad'] ?? 0).toDouble(),
      precioBs: (map['precio_bs'] ?? 0).toDouble(),
      presentacionCodigo: map['presentacion_codigo']?.toString(),
      presentacionNombre: map['presentacion_nombre']?.toString(),
      presentacionesDisponibles: map['presentaciones_disponibles'] is List
          ? List<Map<String, dynamic>>.from(
              (map['presentaciones_disponibles'] as List).map(
                (e) => Map<String, dynamic>.from(e as Map),
              ),
            )
          : const [],
      estado: map['estado'] ?? 'pendiente',
      cantidadPreparada: (map['cantidad_preparada'] ?? 0).toDouble(),
      motivoFaltante: map['motivo_faltante'],
      montoReembolso: (map['monto_reembolso'] ?? 0).toDouble(),
      incidenciaEstado: map['incidencia_estado']?.toString() ?? 'ninguna',
      incidenciaNotificada: map['incidencia_notificada'] == true,
      motivoIncidencia: map['motivo_incidencia']?.toString(),
      propuestaSustitucion: map['propuesta_sustitucion'] is Map
          ? Map<String, dynamic>.from(map['propuesta_sustitucion'] as Map)
          : null,
      respuestaCliente: map['respuesta_cliente']?.toString(),
    );
  }
}

class Faltante {
  final String productoId;
  final String nombre;
  final double cantidadSolicitada;
  final String motivo;
  final double montoReembolso;
  final DateTime fechaRegistro;

  Faltante({
    required this.productoId,
    required this.nombre,
    required this.cantidadSolicitada,
    required this.motivo,
    required this.montoReembolso,
    required this.fechaRegistro,
  });

  Map<String, dynamic> toMap() {
    return {
      'producto_id': productoId,
      'nombre': nombre,
      'cantidad_solicitada': cantidadSolicitada,
      'motivo': motivo,
      'monto_reembolso': montoReembolso,
      'fecha_registro': Timestamp.fromDate(fechaRegistro),
    };
  }

  factory Faltante.fromMap(Map<String, dynamic> map) {
    return Faltante(
      productoId: map['producto_id'] ?? '',
      nombre: map['nombre'] ?? '',
      cantidadSolicitada: (map['cantidad_solicitada'] ?? 0).toDouble(),
      motivo: map['motivo'] ?? '',
      montoReembolso: (map['monto_reembolso'] ?? 0).toDouble(),
      fechaRegistro:
          (map['fecha_registro'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class HistorialEstado {
  final String estado;
  final String? anteriorEstado;
  final DateTime fecha;
  final String usuarioId;
  final String usuarioNombre;
  final String? observaciones;

  HistorialEstado({
    required this.estado,
    this.anteriorEstado,
    required this.fecha,
    required this.usuarioId,
    required this.usuarioNombre,
    this.observaciones,
  });

  Map<String, dynamic> toMap() {
    return {
      'estado': estado,
      'anterior_estado': anteriorEstado,
      'fecha': Timestamp.fromDate(fecha),
      'usuario_id': usuarioId,
      'usuario_nombre': usuarioNombre,
      'observaciones': observaciones,
    };
  }

  factory HistorialEstado.fromMap(Map<String, dynamic> map) {
    return HistorialEstado(
      estado: map['estado'] ?? '',
      anteriorEstado: map['anterior_estado'],
      fecha: (map['fecha'] as Timestamp?)?.toDate() ?? DateTime.now(),
      usuarioId: map['usuario_id'] ?? '',
      usuarioNombre: map['usuario_nombre'] ?? '',
      observaciones: map['observaciones'],
    );
  }
}
