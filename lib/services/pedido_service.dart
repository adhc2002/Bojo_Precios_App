import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../constants/pedido_estados.dart';
import '../models/item_pedido.dart';
import '../models/notificacion.dart';
import '../models/pedido.dart';
import 'notificacion_service.dart';

class PedidoService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  late final CollectionReference<Map<String, dynamic>> _pedidosRef =
      _db.collection('pedidos');
  final NotificacionService _notifService = NotificacionService();

  String generarCodigo() {
    final now = DateTime.now();
    final random = Random().nextInt(9000) + 1000;
    final yy = (now.year % 100).toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return 'MB-$yy$mm$dd-$random';
  }

  String generarCodigoRetiro() =>
      (Random().nextInt(9000) + 1000).toString();

  Map<String, dynamic> _copyData(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = Map<String, dynamic>.from(doc.data() ?? <String, dynamic>{});
    data['id'] = doc.id;
    data['estado'] = PedidoEstados.normalizarEstadoLegacy(
      data['estado'],
      tipo: data['tipo']?.toString(),
    );
    return data;
  }

  Future<String> crearPedido(Pedido pedido) async {
    final docRef = _pedidosRef.doc();
    final now = DateTime.now();

    pedido.id = docRef.id;
    pedido.codigo = pedido.codigo.isEmpty ? generarCodigo() : pedido.codigo;
    pedido.estado = PedidoEstado.pagoPendiente;
    pedido.estadoPago = EstadoPago.pendiente;
    pedido.fechaCreacion = now;
    pedido.fechaActualizacion = now;
    pedido.codigoRetiro = pedido.codigoRetiro ?? generarCodigoRetiro();
    pedido.codigoEntrega = pedido.codigoEntrega ?? generarCodigoRetiro();

    pedido.historial.add(
      HistorialEstado(
        estado: PedidoEstado.pagoPendiente.name,
        fecha: now,
        usuarioId: pedido.clienteCedula,
        usuarioNombre: pedido.clienteNombre,
        observaciones: 'Pedido creado por el cliente',
      ),
    );

    await docRef.set(pedido.toMap());

    if (pedido.socioId.isNotEmpty) {
      await _notifService.crearNotificacion(
        usuarioId: pedido.socioId,
        usuarioTipo: 'socio',
        titulo: 'Nuevo pedido #${pedido.codigo}',
        cuerpo:
            '${pedido.items.length} producto(s) · Bs. ${pedido.totalFinalBs.toStringAsFixed(2)}',
        tipo: TipoNotificacion.nuevoPedido,
        pedidoId: docRef.id,
        pedidoCodigo: pedido.codigo,
      );
    }

    return docRef.id;
  }

  Future<void> actualizarEstado({
    required String pedidoId,
    required PedidoEstado nuevoEstado,
    required String usuarioId,
    required String usuarioNombre,
    String? observaciones,
  }) async {
    final docRef = _pedidosRef.doc(pedidoId);

    await _db.runTransaction((transaction) async {
      final snap = await transaction.get(docRef);
      if (!snap.exists) throw Exception('Pedido no encontrado');

      final data = Map<String, dynamic>.from(snap.data() ?? {});
      final estadoRaw = data['estado'];
      final estadoActual = PedidoEstados.fromRaw(
        estadoRaw,
        tipo: data['tipo']?.toString(),
      );
      final estadoActualNombre = estadoActual.name;

      if (estadoActual == nuevoEstado) return;

      final esLegacy = estadoRaw != estadoActualNameForStored(estadoActual);
      final transicionValida = PedidoEstados.esTransicionValida(
        estadoActual,
        nuevoEstado,
      );

      if (!transicionValida) {
        throw Exception(
          'Transición inválida: ${estadoActual.name} → ${nuevoEstado.name}',
        );
      }

      final historialRaw = data['historial'];
      final historial = <Map<String, dynamic>>[];
      if (historialRaw is List) {
        for (final item in historialRaw) {
          if (item is Map) {
            historial.add(Map<String, dynamic>.from(item));
          }
        }
      }

      historial.add({
        'estado': nuevoEstado.name,
        'anterior_estado': estadoRaw?.toString() ?? estadoActualNombre,
        'fecha': Timestamp.now(),
        'usuario_id': usuarioId,
        'usuario_nombre': usuarioNombre,
        'observaciones': observaciones,
      });

      final update = <String, dynamic>{
        'estado': nuevoEstado.name,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
        'historial': historial,
      };

      if (esLegacy) {
        update['estado_migrado_desde'] = estadoRaw;
      }

      transaction.update(docRef, update);
    });

    final actualizado = await getPedido(pedidoId);
    if (actualizado != null) {
      try {
        await _notificarCambioEstado(
          pedido: actualizado,
          nuevoEstado: nuevoEstado,
          observaciones: observaciones,
        );
      } catch (_) {
        // Las notificaciones no deben bloquear el cambio de estado.
      }
    }
  }

  String estadoActualNameForStored(PedidoEstado estado) => estado.name;

  Future<void> _notificarCambioEstado({
    required Pedido pedido,
    required PedidoEstado nuevoEstado,
    String? observaciones,
  }) async {
    final pedidoId = pedido.id ?? '';
    final pedidoCodigo = pedido.codigo;
    final clienteCedula = pedido.clienteCedula;

    if (clienteCedula.isEmpty || pedidoId.isEmpty) return;

    switch (nuevoEstado) {
      case PedidoEstado.pagoConfirmado:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pago confirmado',
          cuerpo: 'Tu pedido #$pedidoCodigo fue verificado. ¡Lo preparamos!',
          tipo: TipoNotificacion.pagoConfirmado,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.pagoRechazado:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pago rechazado',
          cuerpo: observaciones ?? 'Tu pago no pudo ser verificado.',
          tipo: TipoNotificacion.pagoRechazado,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.preparando:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Preparando tu mercado',
          cuerpo: 'Estamos armando tu pedido #$pedidoCodigo.',
          tipo: TipoNotificacion.preparando,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.preparado:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pedido preparado',
          cuerpo: 'Tu mercado #$pedidoCodigo está listo para facturar.',
          tipo: TipoNotificacion.preparado,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.procesadoEnCaja:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Factura procesada',
          cuerpo: 'Tu pedido #$pedidoCodigo fue registrado en caja.',
          tipo: TipoNotificacion.procesadoEnCaja,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.listoParaRetiro:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Listo para retirar',
          cuerpo: 'Tu pedido #$pedidoCodigo está listo para retirar.',
          tipo: TipoNotificacion.listoParaRetiro,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.asignadoADelivery:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Asignado a delivery',
          cuerpo: 'Tu pedido #$pedidoCodigo fue asignado para entrega.',
          tipo: TipoNotificacion.asignadoADelivery,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.enRuta:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Tu pedido va en camino',
          cuerpo: 'El delivery está llevando tu pedido #$pedidoCodigo.',
          tipo: TipoNotificacion.enRuta,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.entregado:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pedido entregado',
          cuerpo: 'Tu pedido #$pedidoCodigo fue entregado.',
          tipo: TipoNotificacion.entregado,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.finalizado:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pedido finalizado',
          cuerpo: 'Gracias por tu compra. Pedido #$pedidoCodigo completado.',
          tipo: TipoNotificacion.finalizado,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      case PedidoEstado.cancelado:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pedido cancelado',
          cuerpo: observaciones ?? 'Tu pedido #$pedidoCodigo fue cancelado.',
          tipo: TipoNotificacion.cancelado,
          pedidoId: pedidoId,
          pedidoCodigo: pedidoCodigo,
        );
        break;
      default:
        break;
    }
  }

  Future<void> reportarPago({
    required String pedidoId,
    required String urlComprobante,
    String? metodoPago,
    double? montoEntregado,
    String? monedaEfectivo,
    String? bancoDestino,
    String? referenciaPago,
    String? titularCedula,
  }) async {
    final doc = await _pedidosRef.doc(pedidoId).get();
    if (!doc.exists) throw Exception('Pedido no encontrado');

    final data = doc.data() ?? {};
    final estadoActual = PedidoEstados.fromRaw(
      data['estado'],
      tipo: data['tipo']?.toString(),
    );

    if (estadoActual != PedidoEstado.pagoPendiente &&
        estadoActual != PedidoEstado.pagoRechazado) {
      throw Exception(
        'El pedido no está disponible para reportar pago (${estadoActual.name}).',
      );
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.pagoEnVerificacion,
      usuarioId: (data['cliente_cedula'] ?? '').toString(),
      usuarioNombre: (data['cliente_nombre'] ?? '').toString(),
      observaciones: 'Pago reportado por el cliente',
    );

    await _pedidosRef.doc(pedidoId).update({
      'estado_pago': EstadoPago.reportado.name,
      'url_comprobante': urlComprobante,
      if (metodoPago != null) 'metodo_pago': metodoPago,
      if (montoEntregado != null) 'monto_entregado': montoEntregado,
      if (monedaEfectivo != null) 'moneda_efectivo': monedaEfectivo,
      if (bancoDestino != null) 'banco_destino': bancoDestino,
      if (referenciaPago != null) 'referencia_pago': referenciaPago,
      if (titularCedula != null) 'titular_cedula': titularCedula,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });

    final socioId = (data['socio_id'] ?? '').toString();
    if (socioId.isNotEmpty) {
      await _notifService.crearNotificacion(
        usuarioId: socioId,
        usuarioTipo: 'socio',
        titulo: 'Pago reportado #${data['codigo'] ?? ''}',
        cuerpo: '${data['cliente_nombre'] ?? ''} adjuntó comprobante de pago.',
        tipo: TipoNotificacion.pagoReportado,
        pedidoId: pedidoId,
        pedidoCodigo: data['codigo']?.toString(),
      );
    }
  }

  Future<void> verificarPago({
    required String pedidoId,
    required bool aprobado,
    required String socioId,
    required String socioNombre,
    String? motivoRechazo,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');

    final estado = pedido.estado;
    if (estado != PedidoEstado.pagoEnVerificacion &&
        estado != PedidoEstado.pagoPendiente) {
      throw Exception(
        'Este pedido no está esperando verificación (${estado.name}).',
      );
    }

    if (!aprobado) {
      await actualizarEstado(
        pedidoId: pedidoId,
        nuevoEstado: PedidoEstado.pagoRechazado,
        usuarioId: socioId,
        usuarioNombre: socioNombre,
        observaciones: motivoRechazo?.trim().isNotEmpty == true
            ? motivoRechazo!.trim()
            : 'Pago rechazado',
      );
      await _pedidosRef.doc(pedidoId).update({
        'estado_pago': EstadoPago.rechazado.name,
      });
      return;
    }

    // Transacción única: cambia estado + escribe metadatos de verificación.
    await _db.runTransaction((transaction) async {
      final snap = await transaction.get(_pedidosRef.doc(pedidoId));
      if (!snap.exists) throw Exception('Pedido no encontrado');

      final data = Map<String, dynamic>.from(snap.data() ?? {});
      final estadoRaw = data['estado'];
      final estadoActual = PedidoEstados.fromRaw(
        estadoRaw,
        tipo: data['tipo']?.toString(),
      );

      if (estadoActual != PedidoEstado.pagoEnVerificacion &&
          estadoActual != PedidoEstado.pagoPendiente) {
        throw Exception(
          'El pedido no está esperando verificación (${estadoActual.name}).',
        );
      }

      final historialRaw = data['historial'];
      final historial = <Map<String, dynamic>>[];
      if (historialRaw is List) {
        for (final item in historialRaw) {
          if (item is Map) {
            historial.add(Map<String, dynamic>.from(item));
          }
        }
      }
      historial.add({
        'estado': PedidoEstado.pagoConfirmado.name,
        'anterior_estado': estadoRaw?.toString() ?? estadoActual.name,
        'fecha': Timestamp.now(),
        'usuario_id': socioId,
        'usuario_nombre': socioNombre,
        'observaciones': 'Pago verificado y confirmado',
      });

      transaction.update(_pedidosRef.doc(pedidoId), {
        'estado': PedidoEstado.pagoConfirmado.name,
        'estado_pago': EstadoPago.confirmado.name,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
        'historial': historial,
        'pago_verificado_por_id': socioId,
        'pago_verificado_por_nombre': socioNombre,
        'pago_verificado_en': FieldValue.serverTimestamp(),
      });
    });

    // Notificación (non-fatal).
    try {
      await _notificarCambioEstado(
        pedido: pedido,
        nuevoEstado: PedidoEstado.pagoConfirmado,
        observaciones: 'Pago verificado y confirmado',
      );
    } catch (_) {}

    // Preparación automática (non-fatal).
    try {
      await iniciarPreparacion(
        pedidoId: pedidoId,
        socioId: socioId,
        socioNombre: socioNombre,
      );
    } catch (_) {}
  }

  Future<void> iniciarPreparacion({
    required String pedidoId,
    required String socioId,
    required String socioNombre,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');

    if (pedido.estado == PedidoEstado.preparando) return;
    if (pedido.estado != PedidoEstado.pagoConfirmado) {
      throw Exception(
        'No se puede iniciar preparación desde ${pedido.estado.name}.',
      );
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.preparando,
      usuarioId: socioId,
      usuarioNombre: socioNombre,
      observaciones: 'Preparación iniciada',
    );
  }

  Future<void> actualizarItemPedido({
    required String pedidoId,
    required int itemIndex,
    required String estado,
    double? cantidadPreparada,
    String? motivoFaltante,
    double? montoReembolso,
  }) async {
    final doc = await _pedidosRef.doc(pedidoId).get();
    if (!doc.exists) throw Exception('Pedido no encontrado');

    final data = doc.data() ?? {};
    final rawItems = data['items'];
    if (rawItems is! List) throw Exception('El pedido no tiene items válidos');

    final items = rawItems
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    if (itemIndex < 0 || itemIndex >= items.length) {
      throw Exception('Índice de item inválido');
    }

    items[itemIndex]['estado'] = estado;
    items[itemIndex]['cantidad_preparada'] = cantidadPreparada ??
        (estado == ItemEstado.preparado.name
            ? (items[itemIndex]['cantidad'] ?? 0)
            : (items[itemIndex]['cantidad_preparada'] ?? 0));
    items[itemIndex]['motivo_faltante'] = motivoFaltante;
    items[itemIndex]['monto_reembolso'] = montoReembolso ??
        (estado == ItemEstado.faltante.name
            ? items[itemIndex]['monto_reembolso'] ?? 0
            : 0);

    await _pedidosRef.doc(pedidoId).update({
      'items': items,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });
  }

  Future<void> guardarPreparacion({
    required String pedidoId,
    required List<ItemPedido> items,
  }) async {
    final totalReembolso = items.fold<double>(
      0,
      (sum, item) => sum + (item.montoReembolso ?? 0),
    );

    final faltantes = items
        .where((item) => item.estado == ItemEstado.faltante.name)
        .map(
          (item) => {
            'producto_id': item.productoId,
            'nombre': item.nombre,
            'cantidad_solicitada': item.cantidad,
            'cantidad_faltante': item.cantidadPreparada > 0
                ? item.cantidad - item.cantidadPreparada
                : item.cantidad,
            'motivo': item.motivoFaltante ?? 'Otro',
            'monto_reembolso': item.montoReembolso ?? 0,
            'fecha_registro': Timestamp.now(),
          },
        )
        .toList();

    await _pedidosRef.doc(pedidoId).update({
      'items': items.map((i) => i.toMap()).toList(),
      'faltantes': faltantes,
      'total_reembolso': totalReembolso,
      'estado_reembolso': totalReembolso > 0
          ? EstadoReembolso.pendiente.name
          : EstadoReembolso.ninguno.name,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });
  }

  Future<void> registrarFaltante({
    required String pedidoId,
    required Faltante faltante,
  }) async {
    final doc = await _pedidosRef.doc(pedidoId).get();
    if (!doc.exists) throw Exception('Pedido no encontrado');

    final data = doc.data() ?? {};
    final raw = data['faltantes'];
    final faltantes = <Map<String, dynamic>>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) faltantes.add(Map<String, dynamic>.from(item));
      }
    }

    final nuevo = faltante.toMap();
    final indice = faltantes.indexWhere(
      (f) => f['producto_id']?.toString() == faltante.productoId,
    );
    if (indice >= 0) {
      faltantes[indice] = nuevo;
    } else {
      faltantes.add(nuevo);
    }

    final totalReembolso = faltantes.fold<double>(
      0,
      (sum, f) => sum + ((f['monto_reembolso'] ?? 0) as num).toDouble(),
    );

    await _pedidosRef.doc(pedidoId).update({
      'faltantes': faltantes,
      'total_reembolso': totalReembolso,
      'estado_reembolso': totalReembolso > 0
          ? EstadoReembolso.pendiente.name
          : EstadoReembolso.ninguno.name,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });

    final clienteCedula = (data['cliente_cedula'] ?? '').toString();
    if (clienteCedula.isNotEmpty) {
      await _notifService.crearNotificacion(
        usuarioId: clienteCedula,
        usuarioTipo: 'cliente',
        titulo: 'Producto no disponible',
        cuerpo:
            '${faltante.nombre} no está disponible. Reembolso: Bs. ${faltante.montoReembolso.toStringAsFixed(2)}',
        tipo: TipoNotificacion.faltante,
        pedidoId: pedidoId,
        pedidoCodigo: data['codigo']?.toString(),
      );
    }
  }

  Future<void> confirmarPreparacion({
    required String pedidoId,
    required String socioId,
    required String socioNombre,
  }) async {
    final doc = await _pedidosRef.doc(pedidoId).get();
    if (!doc.exists) throw Exception('Pedido no encontrado');

    final data = doc.data() ?? {};
    final rawItems = data['items'];
    if (rawItems is! List || rawItems.isEmpty) {
      throw Exception('El pedido no tiene productos para preparar');
    }

    final items = rawItems
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final todosResueltos = items.every(
      (i) => (i['estado'] ?? ItemEstado.pendiente.name).toString() !=
          ItemEstado.pendiente.name,
    );
    if (!todosResueltos) {
      throw Exception('No se puede finalizar: hay productos sin resolver');
    }

    final actual = PedidoEstados.fromRaw(
      data['estado'],
      tipo: data['tipo']?.toString(),
    );
    if (actual != PedidoEstado.preparando) {
      throw Exception(
        'El pedido no está en preparación (${actual.name}).',
      );
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.preparado,
      usuarioId: socioId,
      usuarioNombre: socioNombre,
      observaciones: 'Preparación completada',
    );
  }

  Future<void> registrarFactura({
    required String pedidoId,
    required String numeroFactura,
    String? cajaFisicaId,
    String? facturaFoto,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    final numero = numeroFactura.trim();
    if (numero.isEmpty) throw Exception('Número de factura requerido');

    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');
    if (pedido.estado != PedidoEstado.preparado) {
      throw Exception(
        'No se puede facturar desde ${pedido.estado.name}.',
      );
    }

    await _pedidosRef.doc(pedidoId).update({
      'factura_numero': numero,
      'caja_fisica_id': cajaFisicaId,
      'factura_foto': facturaFoto,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.procesadoEnCaja,
      usuarioId: usuarioId,
      usuarioNombre: usuarioNombre,
      observaciones: 'Factura #$numero registrada',
    );
  }

  Future<void> marcarListo({
    required String pedidoId,
    required String usuarioId,
    required String usuarioNombre,
    required TipoPedido tipo,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');
    if (pedido.estado != PedidoEstado.procesadoEnCaja) {
      throw Exception(
        'No se puede marcar listo desde ${pedido.estado.name}.',
      );
    }

    if (tipo == TipoPedido.delivery) {
      // La caja NO asigna un repartidor automáticamente.
      // El pedido queda procesado y explícitamente pendiente de asignación.
      await prepararDeliveryParaAsignacion(
        pedidoId: pedidoId,
        usuarioId: usuarioId,
        usuarioNombre: usuarioNombre,
      );
      return;
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.listoParaRetiro,
      usuarioId: usuarioId,
      usuarioNombre: usuarioNombre,
      observaciones: 'Pedido listo para retiro',
    );
  }

  Future<void> prepararDeliveryParaAsignacion({
    required String pedidoId,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');
    if (pedido.tipo != TipoPedido.delivery) {
      throw Exception('Este pedido no corresponde a delivery.');
    }
    if (pedido.estado != PedidoEstado.procesadoEnCaja) {
      throw Exception(
        'El pedido debe estar procesado en caja antes de asignar delivery.',
      );
    }

    await _pedidosRef.doc(pedidoId).update({
      'delivery_pendiente_asignacion': true,
      'delivery_aceptado': false,
      'delivery_aceptado_id': FieldValue.delete(),
      'delivery_aceptado_nombre': FieldValue.delete(),
      'delivery_aceptado_fecha': FieldValue.delete(),
      'fecha_actualizacion': FieldValue.serverTimestamp(),
      'historial': FieldValue.arrayUnion([
        HistorialEstado(
          estado: PedidoEstado.procesadoEnCaja.name,
          fecha: DateTime.now(),
          usuarioId: usuarioId,
          usuarioNombre: usuarioNombre,
          observaciones: 'Pedido Delivery pendiente de asignación.',
        ).toMap(),
      ]),
    });
  }

  Future<List<Map<String, dynamic>>> obtenerDeliveriesDisponibles({
    String? sede,
    String? zona,
  }) async {
    final snap = await _db.collection('asociados').limit(250).get();
    final wantedSede = (sede ?? '').trim().toLowerCase();
    final wantedZona = (zona ?? '').trim().toLowerCase();

    final result = <Map<String, dynamic>>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      if (data['activo'] != true) continue;

      final funciones = data['funciones'] is List
          ? (data['funciones'] as List)
              .map((e) => e.toString().trim().toLowerCase())
              .toList()
          : <String>[];
      final delivery = data['delivery'] is Map
          ? Map<String, dynamic>.from(data['delivery'])
          : <String, dynamic>{};

      final habilitado = delivery['habilitado'] == true ||
          funciones.contains('delivery');
      final disponible = delivery['disponible'] == true;
      if (!habilitado || !disponible) continue;

      final socioSede = (data['sede'] ?? '').toString().trim().toLowerCase();
      if (wantedSede.isNotEmpty &&
          socioSede.isNotEmpty &&
          socioSede != wantedSede) {
        continue;
      }

      final zonaIds = delivery['zona_ids'] is List
          ? (delivery['zona_ids'] as List)
              .map((e) => e.toString().trim().toLowerCase())
              .toList()
          : <String>[];
      final zonaNombres = delivery['zonas'] is List
          ? (delivery['zonas'] as List)
              .map((e) => e.toString().trim().toLowerCase())
              .toList()
          : <String>[];

      if (wantedZona.isNotEmpty && zonaIds.isNotEmpty) {
        if (zonaIds.contains(wantedZona)) {
          // La configuración puede guardar directamente el nombre de zona.
        } else if (!zonaNombres.contains(wantedZona)) {
          // Resolvemos IDs contra la colección de zonas para soportar el modelo
          // administrativo actual, donde zona_ids contiene IDs de documentos.
          final matchedByName = <String>[];
          try {
            final zoneSnap = await _db.collection('delivery_zonas').get();
            for (final zoneDoc in zoneSnap.docs) {
              final zone = zoneDoc.data();
              final zoneName = (zone['nombre'] ?? zone['zona'] ?? zone['name'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();
              if (zonaIds.contains(zoneDoc.id.toLowerCase()) &&
                  zoneName.isNotEmpty) {
                matchedByName.add(zoneName);
              }
            }
          } catch (_) {
            // Si no se puede consultar la tabla de zonas, conservamos el filtro por ID.
          }
          if (!matchedByName.contains(wantedZona)) continue;
        }
      } else if (wantedZona.isNotEmpty &&
          zonaIds.isEmpty &&
          zonaNombres.isNotEmpty &&
          !zonaNombres.contains(wantedZona)) {
        continue;
      }

      result.add({
        'id': doc.id,
        'nombre': data['nombre']?.toString() ?? 'Sin nombre',
        'sede': data['sede']?.toString() ?? '',
        'whatsapp': data['whatsapp']?.toString() ?? '',
        'vehiculo': delivery['vehiculo']?.toString() ?? '',
        'placa': delivery['placa']?.toString() ?? '',
        'zona_ids': zonaIds,
      });
    }

    result.sort((a, b) =>
        a['nombre'].toString().toLowerCase().compareTo(b['nombre'].toString().toLowerCase()));
    return result;
  }

  Future<void> asignarDelivery({
    required String pedidoId,
    required String deliveryId,
    required String deliveryNombre,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');
    if (pedido.tipo != TipoPedido.delivery) {
      throw Exception('Este pedido no corresponde a delivery.');
    }
    if (pedido.estado != PedidoEstado.procesadoEnCaja &&
        pedido.estado != PedidoEstado.asignadoADelivery) {
      throw Exception('El pedido debe estar procesado en caja para asignar un delivery.');
    }

    final current = (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    if (current['delivery_pendiente_asignacion'] != true &&
        pedido.estado != PedidoEstado.asignadoADelivery) {
      throw Exception('El pedido todavía no está listo para asignación.');
    }

    final socioSnap = await _db.collection('asociados').doc(deliveryId).get();
    if (!socioSnap.exists) throw Exception('Delivery no encontrado.');
    final socio = socioSnap.data() ?? <String, dynamic>{};
    final funciones = (socio['funciones'] is List)
        ? (socio['funciones'] as List).map((e) => e.toString().toLowerCase()).toList()
        : <String>[];
    final delivery = socio['delivery'] is Map
        ? Map<String, dynamic>.from(socio['delivery'])
        : <String, dynamic>{};
    final habilitado = delivery['habilitado'] == true || funciones.contains('delivery');
    final disponible = delivery['disponible'] == true;
    if (socio['activo'] != true || !habilitado || !disponible) {
      throw Exception('El Delivery seleccionado ya no está disponible.');
    }

    if (pedido.sede.trim().isNotEmpty &&
        (socio['sede'] ?? '').toString().trim().isNotEmpty &&
        (socio['sede'] ?? '').toString().trim().toLowerCase() !=
            pedido.sede.trim().toLowerCase()) {
      throw Exception('El Delivery seleccionado pertenece a otra sede.');
    }

    if (pedido.estado == PedidoEstado.procesadoEnCaja) {
      await actualizarEstado(
        pedidoId: pedidoId,
        nuevoEstado: PedidoEstado.asignadoADelivery,
        usuarioId: usuarioId,
        usuarioNombre: usuarioNombre,
        observaciones: 'Delivery asignado: $deliveryNombre',
      );
    }

    await _pedidosRef.doc(pedidoId).update({
      'delivery_asignado_id': deliveryId,
      'delivery_asignado_nombre': deliveryNombre,
      'repartidor_id': deliveryId,
      'repartidor_nombre': deliveryNombre,
      'delivery_pendiente_asignacion': false,
      'delivery_aceptado': false,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });

    // La asignación no inicia la ruta. El delivery debe aceptarla/iniciarla.
    await _pedidosRef.doc(pedidoId).update({
      'historial': FieldValue.arrayUnion([
        HistorialEstado(
          estado: PedidoEstado.asignadoADelivery.name,
          fecha: DateTime.now(),
          usuarioId: usuarioId,
          usuarioNombre: usuarioNombre,
          observaciones: 'Delivery asignado: $deliveryNombre',
        ).toMap(),
      ]),
    });

    await _notifService.crearNotificacion(
      usuarioId: deliveryId,
      usuarioTipo: 'socio',
      titulo: '🛵 Nueva entrega asignada',
      cuerpo: 'Pedido #${pedido.codigo} listo para aceptar. Revisa la dirección y toca “Coger orden”.',
      tipo: TipoNotificacion.asignadoADelivery,
      pedidoId: pedidoId,
      pedidoCodigo: pedido.codigo,
      datosExtra: <String, dynamic>{
        'accion': 'delivery_pendiente_aceptar',
        'delivery_id': deliveryId,
        'direccion': pedido.clienteDireccion,
        'zona': pedido.clienteZona,
      },
    );
  }

  Future<void> aceptarDelivery({
    required String pedidoId,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado.');
    if (pedido.estado != PedidoEstado.asignadoADelivery) {
      throw Exception('Esta orden ya no está pendiente por aceptar.');
    }

    final ref = _pedidosRef.doc(pedidoId);
    await _db.runTransaction((transaction) async {
      final snap = await transaction.get(ref);
      if (!snap.exists) throw Exception('Pedido no encontrado.');
      final data = snap.data() ?? <String, dynamic>{};
      final estado = PedidoEstados.fromRaw(data['estado'], tipo: data['tipo']?.toString());
      final assigned = (data['delivery_asignado_id'] ?? data['repartidor_id'] ?? '').toString();
      if (estado != PedidoEstado.asignadoADelivery) {
        throw Exception('Esta orden ya no está pendiente por aceptar.');
      }
      if (assigned != usuarioId) {
        throw Exception('Esta orden no está asignada a tu usuario.');
      }

      final historial = <Map<String, dynamic>>[];
      final rawHistorial = data['historial'];
      if (rawHistorial is List) {
        for (final item in rawHistorial) {
          if (item is Map) historial.add(Map<String, dynamic>.from(item));
        }
      }
      historial.add({
        'estado': PedidoEstado.asignadoADelivery.name,
        'anterior_estado': PedidoEstado.asignadoADelivery.name,
        'evento': 'delivery_aceptado',
        'fecha': Timestamp.now(),
        'usuario_id': usuarioId,
        'usuario_nombre': usuarioNombre,
        'observaciones': 'Delivery aceptó la orden.',
      });
      transaction.update(ref, {
        'delivery_aceptado': true,
        'delivery_aceptado_id': usuarioId,
        'delivery_aceptado_nombre': usuarioNombre,
        'delivery_aceptado_fecha': FieldValue.serverTimestamp(),
        'fecha_actualizacion': FieldValue.serverTimestamp(),
        'historial': historial,
      });
    });
  }

  Future<void> iniciarRuta({
    required String pedidoId,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');
    if (pedido.estado != PedidoEstado.asignadoADelivery) {
      throw Exception(
        'No se puede iniciar la ruta desde ${pedido.estado.name}.',
      );
    }
    final raw = (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    final assigned = (raw['delivery_asignado_id'] ?? raw['repartidor_id'] ?? '').toString();
    if (assigned != usuarioId) {
      throw Exception('Esta orden no está asignada a tu usuario.');
    }
    if (raw['delivery_aceptado'] != true) {
      throw Exception('Primero debes coger/aceptar la orden.');
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.enRuta,
      usuarioId: usuarioId,
      usuarioNombre: usuarioNombre,
      observaciones: 'Pedido salió a ruta',
    );

    final rawPedido = (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    final deliveryId = (rawPedido['delivery_asignado_id'] ?? rawPedido['repartidor_id'] ?? '').toString();
    if (deliveryId.isNotEmpty) {
      await _db.collection('asociados').doc(deliveryId).update({
        'delivery.disponible': false,
        'delivery.ultimo_estado': 'en_ruta',
        'delivery.ultimo_pedido_id': pedidoId,
        'updated_at': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> confirmarEntrega({
    required String pedidoId,
    required String usuarioId,
    required String usuarioNombre,
    String? codigoVerificacion,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');

    if (codigoVerificacion != null) {
      final esperado = (pedido.esDelivery
              ? pedido.codigoEntrega
              : pedido.codigoRetiro)
          ?.trim();
      if (esperado == null || esperado.isEmpty ||
          codigoVerificacion.trim() != esperado) {
        throw Exception('Código de verificación incorrecto');
      }
    }

    if (pedido.estado != PedidoEstado.enRuta &&
        pedido.estado != PedidoEstado.listoParaRetiro &&
        pedido.estado != PedidoEstado.asignadoADelivery &&
        pedido.estado != PedidoEstado.llegoAlDestino) {
      throw Exception(
        'El pedido no está disponible para entrega (${pedido.estado.name}).',
      );
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.entregado,
      usuarioId: usuarioId,
      usuarioNombre: usuarioNombre,
      observaciones: 'Entrega confirmada',
    );

    await _pedidosRef.doc(pedidoId).update({
      'fecha_entrega': FieldValue.serverTimestamp(),
    });

    final rawPedido = (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    final deliveryId = (rawPedido['delivery_asignado_id'] ?? rawPedido['repartidor_id'] ?? '').toString();
    if (deliveryId.isNotEmpty) {
      await _db.collection('asociados').doc(deliveryId).update({
        'delivery.disponible': true,
        'delivery.ultimo_estado': 'disponible',
        'updated_at': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> finalizarPedido({
    required String pedidoId,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.finalizado,
      usuarioId: usuarioId,
      usuarioNombre: usuarioNombre,
      observaciones: 'Pedido finalizado',
    );
  }

  Future<void> cancelarPedido({
    required String pedidoId,
    required String motivo,
    required String usuarioId,
    required String usuarioNombre,
  }) async {
    final pedido = await getPedido(pedidoId);
    if (pedido == null) throw Exception('Pedido no encontrado');
    if (pedido.estado == PedidoEstado.finalizado ||
        pedido.estado == PedidoEstado.cancelado ||
        pedido.estado == PedidoEstado.entregado) {
      throw Exception('El pedido ya no puede cancelarse');
    }

    await actualizarEstado(
      pedidoId: pedidoId,
      nuevoEstado: PedidoEstado.cancelado,
      usuarioId: usuarioId,
      usuarioNombre: usuarioNombre,
      observaciones: motivo,
    );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamPedidosCrudosPorSocio(String socioId) {
    return _pedidosRef.where('socio_id', isEqualTo: socioId).snapshots();
  }

  Stream<List<Pedido>> pedidosPorSocio(String socioId) {
    return _pedidosRef
        .where('socio_id', isEqualTo: socioId)
        .snapshots()
        .map((snap) {
      final pedidos = snap.docs.map((doc) {
        final data = _copyData(doc);
        return Pedido.fromMap(data);
      }).toList();
      pedidos.sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));
      return pedidos;
    });
  }

  Stream<List<Pedido>> pedidosPorCliente(String cedula) {
    return _pedidosRef
        .where('cliente_cedula', isEqualTo: cedula)
        .snapshots()
        .map((snap) {
      final pedidos = snap.docs.map((doc) {
        final data = _copyData(doc);
        return Pedido.fromMap(data);
      }).toList();
      pedidos.sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));
      return pedidos;
    });
  }

  Future<Pedido?> getPedido(String pedidoId) async {
    final doc = await _pedidosRef.doc(pedidoId).get();
    if (!doc.exists) return null;
    return Pedido.fromMap(_copyData(doc));
  }
}
