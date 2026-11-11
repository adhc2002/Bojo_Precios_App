import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../constants/pedido_estados.dart';
import '../models/item_pedido.dart';
import '../models/notificacion.dart';
import '../models/pedido.dart';
import 'notificacion_service.dart';

class PedidoService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  late final CollectionReference<Map<String, dynamic>> _pedidosRef = _db
      .collection('pedidos');
  final NotificacionService _notifService = NotificacionService();

  String generarCodigo() {
    final now = DateTime.now();
    final random = Random().nextInt(9000) + 1000;
    final yy = (now.year % 100).toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return 'MB-$yy$mm$dd-$random';
  }

  String generarCodigoRetiro() => (Random().nextInt(9000) + 1000).toString();

  Map<String, dynamic> _copyData(DocumentSnapshot<Map<String, dynamic>> doc) {
    return _normalizarData(
      Map<String, dynamic>.from(doc.data() ?? <String, dynamic>{}),
      doc.id,
    );
  }

  Map<String, dynamic> _normalizarData(Map<String, dynamic> data, String id) {
    data['id'] = id;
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

    // La transacción devuelve los datos ya actualizados para la notificación,
    // evitando una re-lectura del mismo documento.
    final dataPost = await _db.runTransaction<Map<String, dynamic>?>((
      transaction,
    ) async {
      final snap = await transaction.get(docRef);
      if (!snap.exists) throw Exception('Pedido no encontrado');

      final data = Map<String, dynamic>.from(snap.data() ?? {});
      final estadoRaw = data['estado'];
      final estadoActual = PedidoEstados.fromRaw(
        estadoRaw,
        tipo: data['tipo']?.toString(),
      );
      final estadoActualNombre = estadoActual.name;

      if (estadoActual == nuevoEstado) return null;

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

      // Estado post-update sin volver a leer el documento.
      final post = Map<String, dynamic>.from(data);
      post['estado'] = nuevoEstado.name;
      post['historial'] = historial;
      post['fecha_actualizacion'] = Timestamp.now();
      return _normalizarData(post, docRef.id);
    });

    if (dataPost != null) {
      try {
        await _notificarCambioEstado(
          pedido: Pedido.fromMap(dataPost),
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
      case PedidoEstado.pagoEnVerificacion:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Pago recibido',
          cuerpo:
              'Recibimos el comprobante del pedido #$pedidoCodigo y está en revisión.',
          tipo: TipoNotificacion.pagoReportado,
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
      case PedidoEstado.llegoAlDestino:
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'El delivery llegó',
          cuerpo:
              observaciones ??
              'El repartidor llegó con tu pedido #$pedidoCodigo.',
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
    // Devuelve los datos post-update para reutilizarlos en la notificación
    // y en la preparación, sin re-leer el documento.
    final dataPost = await _db.runTransaction<Map<String, dynamic>?>((
      transaction,
    ) async {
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

      final now = Timestamp.now();
      transaction.update(_pedidosRef.doc(pedidoId), {
        'estado': PedidoEstado.pagoConfirmado.name,
        'estado_pago': EstadoPago.confirmado.name,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
        'historial': historial,
        'pago_verificado_por_id': socioId,
        'pago_verificado_por_nombre': socioNombre,
        'pago_verificado_en': FieldValue.serverTimestamp(),
      });

      final post = Map<String, dynamic>.from(data);
      post['estado'] = PedidoEstado.pagoConfirmado.name;
      post['estado_pago'] = EstadoPago.confirmado.name;
      post['historial'] = historial;
      post['fecha_actualizacion'] = now;
      post['pago_verificado_por_id'] = socioId;
      post['pago_verificado_por_nombre'] = socioNombre;
      return _normalizarData(post, pedidoId);
    });

    final pedidoPost = dataPost != null ? Pedido.fromMap(dataPost) : pedido;

    // Notificación (non-fatal).
    try {
      await _notificarCambioEstado(
        pedido: pedidoPost,
        nuevoEstado: PedidoEstado.pagoConfirmado,
        observaciones: 'Pago verificado y confirmado',
      );
    } catch (_) {}

    // Preparación automática (non-fatal). Reutiliza el pedido ya leído
    // para no hacer otra lectura del mismo documento.
    try {
      await iniciarPreparacion(
        pedidoId: pedidoId,
        socioId: socioId,
        socioNombre: socioNombre,
        pedidoCargado: pedidoPost,
      );
    } catch (_) {}
  }

  Future<void> iniciarPreparacion({
    required String pedidoId,
    required String socioId,
    required String socioNombre,
    Pedido? pedidoCargado,
  }) async {
    final pedido = pedidoCargado ?? await getPedido(pedidoId);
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
    items[itemIndex]['cantidad_preparada'] =
        cantidadPreparada ??
        (estado == ItemEstado.preparado.name
            ? (items[itemIndex]['cantidad'] ?? 0)
            : (items[itemIndex]['cantidad_preparada'] ?? 0));
    items[itemIndex]['motivo_faltante'] = motivoFaltante;
    items[itemIndex]['monto_reembolso'] =
        montoReembolso ??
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
    final incidenciasNotificar = items
        .where(
          (item) =>
              item.estado == ItemEstado.faltante.name &&
              !item.incidenciaNotificada,
        )
        .toList();
    final itemsPersistidos = items.map((item) {
      if (item.estado == ItemEstado.faltante.name) {
        item.incidenciaEstado = 'requiere_respuesta_cliente';
        if (!item.incidenciaNotificada) item.incidenciaNotificada = true;
      }
      return item;
    }).toList();
    final totalReembolso = itemsPersistidos.fold<double>(
      0,
      (sum, item) => sum + (item.montoReembolso ?? 0),
    );

    final faltantes = itemsPersistidos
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
      'items': itemsPersistidos.map((i) => i.toMap()).toList(),
      'faltantes': faltantes,
      'total_reembolso': totalReembolso,
      'estado_reembolso': totalReembolso > 0
          ? EstadoReembolso.pendiente.name
          : EstadoReembolso.ninguno.name,
      'fecha_actualizacion': FieldValue.serverTimestamp(),
    });

    final pedido = await _pedidosRef.doc(pedidoId).get();
    final data = pedido.data() ?? {};
    final clienteCedula = data['cliente_cedula']?.toString() ?? '';
    if (clienteCedula.isNotEmpty) {
      for (final item in incidenciasNotificar) {
        await _notifService.crearNotificacion(
          usuarioId: clienteCedula,
          usuarioTipo: 'cliente',
          titulo: 'Necesitamos tu decisión',
          cuerpo:
              '${item.nombre} no está disponible. Entra al pedido para solicitar reembolso o elegir un reemplazo.',
          tipo: TipoNotificacion.faltante,
          pedidoId: pedidoId,
          pedidoCodigo: data['codigo']?.toString(),
          datosExtra: {'accion': 'resolver_incidencia'},
        );
      }
    }
  }

  /// El cliente puede enviar una solicitud de reembolso o proponer un artículo
  /// alternativo. No modifica totales ni confirma el reemplazo: el socio debe
  /// verificar disponibilidad y, si hay diferencia a favor de Mi Bojó, pago.
  Future<void> responderIncidencia({
    required String pedidoId,
    required int itemIndex,
    required Map<String, dynamic> respuesta,
  }) async {
    final ref = _pedidosRef.doc(pedidoId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('Pedido no encontrado');
      final data = snap.data() ?? {};
      final items = data['items'];
      if (items is! List || itemIndex < 0 || itemIndex >= items.length) {
        throw Exception('El producto de la incidencia ya no está disponible.');
      }
      final item = items[itemIndex];
      if (item is! Map || item['estado'] != ItemEstado.faltante.name) {
        throw Exception('Esta incidencia ya fue resuelta.');
      }
      final raw = data['respuestas_incidencias'];
      final respuestas = raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      final clave = 'item_$itemIndex';
      final anterior = respuestas[clave];
      if (anterior is Map && anterior['accion'] != null) {
        throw Exception('Ya enviaste una respuesta para este producto.');
      }
      respuestas[clave] = {...respuesta, 'enviado_en': Timestamp.now()};
      tx.update(ref, {
        'respuestas_incidencias': respuestas,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> adjuntarComprobanteDiferencia({
    required String pedidoId,
    required int itemIndex,
    required String imageUrl,
  }) async {
    final ref = _pedidosRef.doc(pedidoId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) throw Exception('Pedido no encontrado.');
      final raw = data['respuestas_incidencias'];
      final respuestas = raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      final key = 'item_$itemIndex';
      final current = respuestas[key];
      if (current is! Map || current['accion'] != 'aceptar_sustitucion') {
        throw Exception('Primero debes aceptar la sustitución.');
      }
      final respuesta = Map<String, dynamic>.from(current);
      final diferencia = ((respuesta['diferencia_total_bs'] ?? 0) as num)
          .toDouble();
      if (diferencia <= 0)
        throw Exception('Este reemplazo no requiere diferencia.');
      respuesta['comprobante_diferencia_url'] = imageUrl;
      respuesta['pago_diferencia_estado'] = 'pendiente_verificacion';
      respuestas[key] = respuesta;
      tx.update(ref, {
        'respuestas_incidencias': respuestas,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> verificarComprobanteDiferencia({
    required String pedidoId,
    required int itemIndex,
    required bool aprobado,
    required String socioId,
  }) async {
    final ref = _pedidosRef.doc(pedidoId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) throw Exception('Pedido no encontrado.');
      final raw = data['respuestas_incidencias'];
      final respuestas = raw is Map
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
      final key = 'item_$itemIndex';
      final current = respuestas[key];
      if (current is! Map || current['comprobante_diferencia_url'] == null) {
        throw Exception('El cliente aún no adjunta el comprobante.');
      }
      final respuesta = Map<String, dynamic>.from(current);
      respuesta['pago_diferencia_estado'] = aprobado
          ? 'verificado'
          : 'rechazado';
      respuesta['pago_diferencia_verificado_por'] = socioId;
      respuesta['pago_diferencia_verificado_en'] = Timestamp.now();
      respuestas[key] = respuesta;
      tx.update(ref, {
        'respuestas_incidencias': respuestas,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
      });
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
      (i) =>
          (i['estado'] ?? ItemEstado.pendiente.name).toString() !=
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
      throw Exception('El pedido no está en preparación (${actual.name}).');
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
      throw Exception('No se puede facturar desde ${pedido.estado.name}.');
    }

    final doc = await _pedidosRef.doc(pedidoId).get();
    final raw = doc.data() ?? {};
    final rawItems = raw['items'];
    final rawReplies = raw['respuestas_incidencias'];
    final replies = rawReplies is Map
        ? Map<String, dynamic>.from(rawReplies)
        : <String, dynamic>{};
    var totalReembolsoAjustado = 0.0;
    var diferenciaPorCobrar = 0.0;
    var hayIncidencias = false;
    final itemsFinales = <Map<String, dynamic>>[];
    if (rawItems is List) {
      for (var index = 0; index < rawItems.length; index++) {
        final rawItem = rawItems[index];
        if (rawItem is! Map) continue;
        final itemMap = Map<String, dynamic>.from(rawItem);
        if (itemMap['estado'] != ItemEstado.faltante.name) {
          itemsFinales.add(itemMap);
          continue;
        }
        hayIncidencias = true;
        final response = replies['item_$index'];
        if (response is! Map || response['accion'] == null) {
          throw Exception(
            'Falta la respuesta del cliente para ${rawItem['nombre'] ?? 'un producto'}.',
          );
        }
        final prepared = ((rawItem['cantidad_preparada'] ?? 0) as num)
            .toDouble();
        final requested = ((rawItem['cantidad'] ?? 0) as num).toDouble();
        final missingQty = (requested - prepared)
            .clamp(0, requested)
            .toDouble();
        final unitPrice = ((rawItem['precio_bs'] ?? 0) as num).toDouble();
        final originalMissingTotal = unitPrice * missingQty;
        if (response['accion'] == 'reembolso') {
          totalReembolsoAjustado += originalMissingTotal;
          itemsFinales.add(itemMap);
        } else if (response['accion'] == 'aceptar_sustitucion') {
          final proposal = rawItem['propuesta_sustitucion'];
          if (proposal is! Map)
            throw Exception(
              'No existe una sustitución propuesta para ${rawItem['nombre']}.',
            );
          final difference = ((proposal['diferencia_total_bs'] ?? 0) as num)
              .toDouble();
          if (difference > 0) {
            if (response['comprobante_diferencia_url'] == null ||
                response['pago_diferencia_estado'] != 'verificado') {
              throw Exception(
                'Falta verificar el comprobante de la diferencia de ${rawItem['nombre']}.',
              );
            }
            diferenciaPorCobrar += difference;
          } else {
            totalReembolsoAjustado += -difference;
          }
          final preparedQty = (requested - missingQty)
              .clamp(0, requested)
              .toDouble();
          final replacement = Map<String, dynamic>.from(proposal);
          final replacementLine = <String, dynamic>{
            ...itemMap,
            'producto_id': replacement['producto_id'] ?? itemMap['producto_id'],
            'nombre': replacement['nombre'] ?? itemMap['nombre'],
            'imagen': replacement['imagen'] ?? itemMap['imagen'],
            'cantidad': missingQty,
            'precio_bs': replacement['precio_bs'] ?? itemMap['precio_bs'],
            'presentacion_codigo': replacement['presentacion_codigo'],
            'presentacion_nombre': replacement['presentacion_nombre'],
            'estado': ItemEstado.preparado.name,
            'cantidad_preparada': missingQty,
            'motivo_faltante': null,
            'monto_reembolso': 0,
            'propuesta_sustitucion': null,
          };
          if (preparedQty > 0) {
            itemMap['cantidad'] = preparedQty;
            itemMap['cantidad_preparada'] = preparedQty;
            itemMap['estado'] = ItemEstado.preparado.name;
            itemMap['motivo_faltante'] = null;
            itemMap['monto_reembolso'] = 0;
            itemMap['propuesta_sustitucion'] = null;
            itemsFinales.add(itemMap);
            itemsFinales.add(replacementLine);
          } else {
            replacementLine['cantidad'] = requested;
            replacementLine['cantidad_preparada'] = requested;
            itemsFinales.add(replacementLine);
          }
        } else {
          throw Exception(
            'La respuesta del cliente para ${rawItem['nombre']} no es válida.',
          );
        }
      }
    }

    final totalFinal =
        (pedido.totalFinalBs - totalReembolsoAjustado + diferenciaPorCobrar)
            .clamp(0, double.infinity)
            .toDouble();
    if (hayIncidencias) {
      final faltantesFinales = itemsFinales
          .where((item) => item['estado'] == ItemEstado.faltante.name)
          .map((item) {
            final cantidad = ((item['cantidad'] ?? 0) as num).toDouble();
            final preparada = ((item['cantidad_preparada'] ?? 0) as num)
                .toDouble();
            return <String, dynamic>{
              'producto_id': item['producto_id'],
              'nombre': item['nombre'],
              'cantidad_solicitada': cantidad,
              'cantidad_faltante': (cantidad - preparada).clamp(0, cantidad),
              'motivo': item['motivo_faltante'] ?? 'Otro',
              'monto_reembolso': item['monto_reembolso'] ?? 0,
              'fecha_registro': Timestamp.now(),
            };
          })
          .toList();
      await _pedidosRef.doc(pedidoId).update({
        'items': itemsFinales,
        'faltantes': faltantesFinales,
        'total_reembolso': totalReembolsoAjustado,
        'estado_reembolso': totalReembolsoAjustado > 0
            ? EstadoReembolso.pendiente.name
            : EstadoReembolso.ninguno.name,
        'total_final_bs': totalFinal,
        'fecha_actualizacion': FieldValue.serverTimestamp(),
      });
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
      throw Exception('No se puede marcar listo desde ${pedido.estado.name}.');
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
    final response = await FirebaseFunctions.instance
        .httpsCallable('consultarDeliveriesDisponibles')
        .call({'sede': sede ?? '', 'zona': zona ?? ''});
    final data = Map<String, dynamic>.from(response.data as Map);
    final raw = data['deliveries'];
    if (raw is! List) return <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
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
      throw Exception(
        'El pedido debe estar procesado en caja para asignar un delivery.',
      );
    }

    final current =
        (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    if (current['delivery_pendiente_asignacion'] != true &&
        pedido.estado != PedidoEstado.asignadoADelivery) {
      throw Exception('El pedido todavía no está listo para asignación.');
    }

    final verification = await FirebaseFunctions.instance
        .httpsCallable('consultarDeliveriesDisponibles')
        .call({
          'deliveryId': deliveryId,
          'sede': pedido.sede,
          'zona': pedido.clienteZona ?? '',
        });
    final result = Map<String, dynamic>.from(verification.data as Map);
    final candidates = result['deliveries'];
    if (candidates is! List || candidates.isEmpty) {
      throw Exception('El Delivery seleccionado ya no está disponible.');
    }
    final socio = Map<String, dynamic>.from(candidates.first as Map);
    final deliveryNombreVerificado = socio['nombre']?.toString() ?? '';
    if (deliveryNombreVerificado.isNotEmpty &&
        deliveryNombreVerificado != deliveryNombre) {
      throw Exception(
        'Los datos del Delivery cambiaron. Actualiza la lista e inténtalo de nuevo.',
      );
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
      cuerpo:
          'Pedido #${pedido.codigo} listo para aceptar. Revisa la dirección y toca “Coger orden”.',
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
      final estado = PedidoEstados.fromRaw(
        data['estado'],
        tipo: data['tipo']?.toString(),
      );
      final assigned =
          (data['delivery_asignado_id'] ?? data['repartidor_id'] ?? '')
              .toString();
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
    final raw =
        (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    final assigned = (raw['delivery_asignado_id'] ?? raw['repartidor_id'] ?? '')
        .toString();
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

    final rawPedido =
        (await _pedidosRef.doc(pedidoId).get()).data() ?? <String, dynamic>{};
    final deliveryId =
        (rawPedido['delivery_asignado_id'] ?? rawPedido['repartidor_id'] ?? '')
            .toString();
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
      final esperado =
          (pedido.esDelivery ? pedido.codigoEntrega : pedido.codigoRetiro)
              ?.trim();
      if (esperado == null ||
          esperado.isEmpty ||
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

    if (pedido.esDelivery && (pedido.repartidorId?.isNotEmpty ?? false)) {
      await FirebaseFunctions.instance
          .httpsCallable('marcarDeliveryDisponibleTrasEntrega')
          .call({'pedidoId': pedidoId});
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

  Stream<QuerySnapshot<Map<String, dynamic>>> streamPedidosCrudosPorSocio(
    String socioId,
  ) {
    return _pedidosRef.where('socio_id', isEqualTo: socioId).snapshots();
  }

  Stream<List<Pedido>> pedidosPorSocio(String socioId) {
    return _pedidosRef.where('socio_id', isEqualTo: socioId).snapshots().map((
      snap,
    ) {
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
