import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/pedido_estados.dart';
import 'item_pedido.dart';

class Pedido {
  String? id;
  String codigo;
  final TipoPedido tipo;
  PedidoEstado estado;
  EstadoPago estadoPago;
  DateTime fechaCreacion;
  DateTime fechaActualizacion;

  String clienteCedula;
  String clienteNombre;
  String clienteToken;
  String? clienteCelular;
  String? clienteDireccion;
  String? clienteUbicacion;
  String? clienteZona;

  String cajaDigitalId;
  String socioId;
  String socioNombre;
  String sede;

  List<ItemPedido> items;
  double subtotalBs;
  double deliveryCostoUsd;
  double costoFleteBaseUsd;
  int totalBultos;
  int bultosGratis;
  double cargoBultosUsd;
  double totalBs;
  double totalUsd;
  double totalFinalBs;
  double totalFinalUsd;

  String metodoPago;
  double? montoEntregado;
  String? monedaEfectivo;
  double vueltoRequerido;
  bool aplicaIgtf;
  double totalIgtfUsd;
  String urlComprobante;
  String? bancoDestino;
  String? referenciaPago;
  String? titularCedula;

  List<Faltante> faltantes;
  Map<String, dynamic> respuestasIncidencias;
  double totalReembolso;
  EstadoReembolso estadoReembolso;

  String? facturaNumero;
  String? cajaFisicaId;
  String? facturaFoto;

  String? codigoRetiro;
  String? codigoEntrega;
  String? repartidorId;
  String? repartidorNombre;

  List<HistorialEstado> historial;

  Pedido({
    this.id,
    required this.codigo,
    required this.tipo,
    this.estado = PedidoEstado.pagoPendiente,
    this.estadoPago = EstadoPago.pendiente,
    DateTime? fechaCreacion,
    DateTime? fechaActualizacion,
    required this.clienteCedula,
    required this.clienteNombre,
    this.clienteToken = '',
    this.clienteCelular,
    this.clienteDireccion,
    this.clienteUbicacion,
    this.clienteZona,
    this.cajaDigitalId = '',
    this.socioId = '',
    this.socioNombre = '',
    this.sede = 'Sanare',
    List<ItemPedido>? items,
    this.subtotalBs = 0,
    this.deliveryCostoUsd = 0,
    this.costoFleteBaseUsd = 0,
    this.totalBultos = 0,
    this.bultosGratis = 0,
    this.cargoBultosUsd = 0,
    this.totalBs = 0,
    this.totalUsd = 0,
    this.totalFinalBs = 0,
    this.totalFinalUsd = 0,
    this.metodoPago = 'transferencia',
    this.montoEntregado,
    this.monedaEfectivo,
    this.vueltoRequerido = 0,
    this.aplicaIgtf = false,
    this.totalIgtfUsd = 0,
    this.urlComprobante = '',
    this.bancoDestino,
    this.referenciaPago,
    this.titularCedula,
    List<Faltante>? faltantes,
    Map<String, dynamic>? respuestasIncidencias,
    this.totalReembolso = 0,
    this.estadoReembolso = EstadoReembolso.ninguno,
    this.facturaNumero,
    this.cajaFisicaId,
    this.facturaFoto,
    this.codigoRetiro,
    this.codigoEntrega,
    this.repartidorId,
    this.repartidorNombre,
    List<HistorialEstado>? historial,
  }) : fechaCreacion = fechaCreacion ?? DateTime.now(),
       fechaActualizacion = fechaActualizacion ?? DateTime.now(),
       items = items ?? [],
       faltantes = faltantes ?? [],
       respuestasIncidencias = respuestasIncidencias ?? {},
       historial = historial ?? [];

  int get productosSolicitados => items.length;
  int get productosPreparados =>
      items.where((i) => i.estado == 'preparado').length;
  int get productosFaltantes =>
      items.where((i) => i.estado == 'faltante').length;
  bool get todosPreparados => items.every((i) => i.estado != 'pendiente');
  bool get tieneFaltantes => faltantes.isNotEmpty;
  bool get esDelivery => tipo == TipoPedido.delivery;
  String get nombreMetodoPago => switch (metodoPago) {
    'transferencia' => 'Transferencia / Pago Móvil',
    'efectivo' => 'Efectivo',
    'punto' => 'Punto al retirar en sede',
    'cashea' => 'Cashea',
    _ => 'No especificado',
  };

  String get nombreEstado => PedidoEstados.nombres[estado] ?? estado.toString();
  String get iconoEstado => PedidoEstados.iconos[estado] ?? '⚪';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'codigo': codigo,
      'tipo': tipo.name,
      'estado': estado.name,
      'estado_pago': estadoPago.name,
      'fecha_creacion': Timestamp.fromDate(fechaCreacion),
      'fecha_actualizacion': Timestamp.fromDate(fechaActualizacion),
      'cliente_cedula': clienteCedula,
      'cliente_nombre': clienteNombre,
      'cliente_token': clienteToken,
      'cliente_celular': clienteCelular,
      'cliente_direccion': clienteDireccion,
      'cliente_ubicacion': clienteUbicacion,
      'cliente_zona': clienteZona,
      'caja_digital_id': cajaDigitalId,
      'socio_id': socioId,
      'socio_nombre': socioNombre,
      'sede': sede,
      'items': items.map((i) => i.toMap()).toList(),
      'subtotal_bs': subtotalBs,
      'delivery_costo_usd': deliveryCostoUsd,
      'costo_flete_base_usd': costoFleteBaseUsd,
      'total_bultos': totalBultos,
      'bultos_gratis': bultosGratis,
      'cargo_bultos_usd': cargoBultosUsd,
      'total_bs': totalBs,
      'total_usd': totalUsd,
      'total_final_bs': totalFinalBs,
      'total_final_usd': totalFinalUsd,
      'metodo_pago': metodoPago,
      'monto_entregado': montoEntregado,
      'moneda_efectivo': monedaEfectivo,
      'vuelto_requerido': vueltoRequerido,
      'aplica_igtf': aplicaIgtf,
      'total_igtf_usd': totalIgtfUsd,
      'url_comprobante': urlComprobante,
      'banco_destino': bancoDestino,
      'referencia_pago': referenciaPago,
      'titular_cedula': titularCedula,
      'faltantes': faltantes.map((f) => f.toMap()).toList(),
      'respuestas_incidencias': respuestasIncidencias,
      'total_reembolso': totalReembolso,
      'estado_reembolso': estadoReembolso.name,
      'factura_numero': facturaNumero,
      'caja_fisica_id': cajaFisicaId,
      'factura_foto': facturaFoto,
      'codigo_retiro': codigoRetiro,
      'codigo_entrega': codigoEntrega,
      'repartidor_id': repartidorId,
      'repartidor_nombre': repartidorNombre,
      'delivery_asignado_id': repartidorId,
      'delivery_asignado_nombre': repartidorNombre,
      'historial': historial.map((h) => h.toMap()).toList(),
    };
  }

  factory Pedido.fromMap(Map<String, dynamic> map) {
    return Pedido(
      id: map['id'],
      codigo: map['codigo'] ?? '',
      tipo: TipoPedido.values.firstWhere(
        (t) => t.name == map['tipo'],
        orElse: () => TipoPedido.apartado,
      ),
      estado: PedidoEstado.values.firstWhere(
        (e) => e.name == map['estado'],
        orElse: () => PedidoEstado.pagoPendiente,
      ),
      estadoPago: EstadoPago.values.firstWhere(
        (e) => e.name == map['estado_pago'],
        orElse: () => EstadoPago.pendiente,
      ),
      fechaCreacion: (map['fecha_creacion'] as Timestamp?)?.toDate(),
      fechaActualizacion: (map['fecha_actualizacion'] as Timestamp?)?.toDate(),
      clienteCedula: map['cliente_cedula'] ?? '',
      clienteNombre: map['cliente_nombre'] ?? '',
      clienteToken: map['cliente_token'] ?? '',
      clienteCelular: map['cliente_celular'],
      clienteDireccion: map['cliente_direccion'],
      clienteUbicacion: map['cliente_ubicacion'],
      clienteZona: map['cliente_zona'],
      cajaDigitalId: map['caja_digital_id'] ?? '',
      socioId: map['socio_id'] ?? '',
      socioNombre: map['socio_nombre'] ?? '',
      sede: map['sede'] ?? 'Sanare',
      items:
          (map['items'] as List<dynamic>?)
              ?.map((i) => ItemPedido.fromMap(i as Map<String, dynamic>))
              .toList() ??
          [],
      subtotalBs: (map['subtotal_bs'] ?? 0).toDouble(),
      deliveryCostoUsd: (map['delivery_costo_usd'] ?? 0).toDouble(),
      costoFleteBaseUsd: (map['costo_flete_base_usd'] ?? 0).toDouble(),
      totalBultos: ((map['total_bultos'] as num?) ?? 0).toInt(),
      bultosGratis: ((map['bultos_gratis'] as num?) ?? 0).toInt(),
      cargoBultosUsd: (map['cargo_bultos_usd'] ?? 0).toDouble(),
      totalBs: (map['total_bs'] ?? 0).toDouble(),
      totalUsd: (map['total_usd'] ?? 0).toDouble(),
      totalFinalBs: (map['total_final_bs'] ?? 0).toDouble(),
      totalFinalUsd: (map['total_final_usd'] ?? 0).toDouble(),
      metodoPago: map['metodo_pago'] ?? 'transferencia',
      montoEntregado: (map['monto_entregado'] ?? 0).toDouble(),
      monedaEfectivo: map['moneda_efectivo'],
      vueltoRequerido: (map['vuelto_requerido'] ?? 0).toDouble(),
      aplicaIgtf: map['aplica_igtf'] ?? false,
      totalIgtfUsd: (map['total_igtf_usd'] ?? 0).toDouble(),
      urlComprobante: map['url_comprobante'] ?? '',
      bancoDestino: map['banco_destino'],
      referenciaPago: map['referencia_pago'],
      titularCedula: map['titular_cedula'],
      faltantes:
          (map['faltantes'] as List<dynamic>?)
              ?.map((f) => Faltante.fromMap(f as Map<String, dynamic>))
              .toList() ??
          [],
      respuestasIncidencias: map['respuestas_incidencias'] is Map
          ? Map<String, dynamic>.from(map['respuestas_incidencias'] as Map)
          : {},
      totalReembolso: (map['total_reembolso'] ?? 0).toDouble(),
      estadoReembolso: EstadoReembolso.values.firstWhere(
        (e) => e.name == map['estado_reembolso'],
        orElse: () => EstadoReembolso.ninguno,
      ),
      facturaNumero: map['factura_numero'],
      cajaFisicaId: map['caja_fisica_id'],
      facturaFoto: map['factura_foto'],
      codigoRetiro: map['codigo_retiro'],
      codigoEntrega: map['codigo_entrega'],
      repartidorId: map['repartidor_id'] ?? map['delivery_asignado_id'],
      repartidorNombre:
          map['repartidor_nombre'] ?? map['delivery_asignado_nombre'],
      historial:
          (map['historial'] as List<dynamic>?)
              ?.map((h) => HistorialEstado.fromMap(h as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}
