import 'package:cloud_firestore/cloud_firestore.dart';

enum TipoNotificacion {
  nuevoPedido,
  pagoReportado,
  pagoConfirmado,
  pagoRechazado,
  preparando,
  preparado,
  faltante,
  procesadoEnCaja,
  listoParaRetiro,
  asignadoADelivery,
  enRuta,
  entregado,
  finalizado,
  cancelado,
  general,
}

class Notificacion {
  final String? id;
  final String usuarioId;
  final String usuarioTipo;
  final String titulo;
  final String cuerpo;
  final TipoNotificacion tipo;
  final String? pedidoId;
  final String? pedidoCodigo;
  final bool leida;
  final DateTime fecha;
  final String fechaDia;
  final Map<String, dynamic>? datosExtra;

  Notificacion({
    this.id,
    required this.usuarioId,
    required this.usuarioTipo,
    required this.titulo,
    required this.cuerpo,
    this.tipo = TipoNotificacion.general,
    this.pedidoId,
    this.pedidoCodigo,
    this.leida = false,
    DateTime? fecha,
    this.datosExtra,
  }) : fecha = fecha ?? DateTime.now(),
       fechaDia = generarFechaDia(fecha ?? DateTime.now());

  static String generarFechaDia(DateTime fecha) {
    return '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toMap() {
    return {
      'usuario_id': usuarioId,
      'usuario_tipo': usuarioTipo,
      'titulo': titulo,
      'cuerpo': cuerpo,
      'tipo': tipo.name,
      'pedido_id': pedidoId,
      'pedido_codigo': pedidoCodigo,
      'leida': leida,
      'fecha': Timestamp.fromDate(fecha),
      'fecha_dia': fechaDia,
      'datos_extra': datosExtra,
    };
  }

  factory Notificacion.fromMap(Map<String, dynamic> map, {String? id}) {
    final fecha = (map['fecha'] as Timestamp?)?.toDate() ?? DateTime.now();
    return Notificacion(
      id: id,
      usuarioId: map['usuario_id'] ?? '',
      usuarioTipo: map['usuario_tipo'] ?? 'cliente',
      titulo: map['titulo'] ?? '',
      cuerpo: map['cuerpo'] ?? '',
      tipo: TipoNotificacion.values.firstWhere(
        (t) => t.name == map['tipo'],
        orElse: () => TipoNotificacion.general,
      ),
      pedidoId: map['pedido_id'],
      pedidoCodigo: map['pedido_codigo'],
      leida: map['leida'] ?? false,
      fecha: fecha,
      datosExtra: map['datos_extra'],
    );
  }

  Notificacion copyWith({bool? leida}) {
    return Notificacion(
      id: id,
      usuarioId: usuarioId,
      usuarioTipo: usuarioTipo,
      titulo: titulo,
      cuerpo: cuerpo,
      tipo: tipo,
      pedidoId: pedidoId,
      pedidoCodigo: pedidoCodigo,
      leida: leida ?? this.leida,
      fecha: fecha,
      datosExtra: datosExtra,
    );
  }
}
