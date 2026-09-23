import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/caja_apertura.dart';


class FlujoTransaccion {
  final String pedidoId;
  final String codigo;
  final String clienteNombre;
  final String clienteCedula;
  final String metodoPago;
  final double totalBs;
  final String estado;
  final String estadoNombre;
  final DateTime fecha;
  final int cantidadItems;
  final String tipo;

  FlujoTransaccion({
    required this.pedidoId,
    required this.codigo,
    required this.clienteNombre,
    required this.clienteCedula,
    required this.metodoPago,
    required this.totalBs,
    required this.estado,
    required this.estadoNombre,
    required this.fecha,
    required this.cantidadItems,
    required this.tipo,
  });
}

class FlujoResumen {
  final double saldoInicial;
  final double totalVentas;
  final int totalPedidos;
  final int pedidosPagados;
  final int pedidosPendientes;
  final double totalPendiente;
  final double saldoEsperado;

  FlujoResumen({
    required this.saldoInicial,
    required this.totalVentas,
    required this.totalPedidos,
    required this.pedidosPagados,
    required this.pedidosPendientes,
    required this.totalPendiente,
    required this.saldoEsperado,
  });
}

class FlujoCajaService {
  final _cajasRef = FirebaseFirestore.instance.collection('cajas_abiertas');
  final _pedidosRef = FirebaseFirestore.instance.collection('pedidos');

  Future<CajaApertura?> getCajaAbierta(String socioId) async {
    try {
      final snap = await _cajasRef
          .where('socio_id', isEqualTo: socioId)
          .where('estado', isEqualTo: 'abierta')
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return CajaApertura.fromMap(snap.docs.first.data(), id: snap.docs.first.id);
    } catch (e) {
      debugPrint('Error getCajaAbierta: $e');
      return null;
    }
  }

  Future<CajaApertura?> getUltimaCajaCerrada(String socioId) async {
    try {
      final snap = await _cajasRef
          .where('socio_id', isEqualTo: socioId)
          .where('estado', isEqualTo: 'cerrada')
          .orderBy('fecha_cierre', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return CajaApertura.fromMap(snap.docs.first.data(), id: snap.docs.first.id);
    } catch (e) {
      debugPrint('Error getUltimaCajaCerrada: $e');
      return null;
    }
  }

  Stream<List<FlujoTransaccion>> getTransaccionesEnVivo(String socioId, DateTime desde) {
    return _pedidosRef
        .where('socio_id', isEqualTo: socioId)
        .where('fecha_creacion', isGreaterThanOrEqualTo: Timestamp.fromDate(desde))
        .orderBy('fecha_creacion', descending: true)
        .snapshots()
        .map((snap) {
      final estadosIgnorar = {'borrador', 'enviado', 'cancelado'};
      return snap.docs.where((d) {
        final estado = d.data()['estado'] ?? '';
        return !estadosIgnorar.contains(estado);
      }).map((d) {
        final data = d.data();
        final estado = data['estado'] ?? '';
        return FlujoTransaccion(
          pedidoId: d.id,
          codigo: data['codigo'] ?? '',
          clienteNombre: data['cliente_nombre'] ?? '',
          clienteCedula: data['cliente_cedula'] ?? '',
          metodoPago: data['metodo_pago'] ?? '',
          totalBs: (data['total_final_bs'] ?? data['total_bs'] ?? 0).toDouble(),
          estado: estado,
          estadoNombre: _nombreEstado(estado),
          fecha: (data['fecha_creacion'] as Timestamp?)?.toDate() ?? DateTime.now(),
          cantidadItems: (data['items'] as List<dynamic>?)?.length ?? 0,
          tipo: data['tipo'] ?? '',
        );
      }).toList();
    });
  }

  Future<FlujoResumen> calcularResumen(String socioId, {DateTime? desde}) async {
    final inicio = desde ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

    final snap = await _pedidosRef
        .where('socio_id', isEqualTo: socioId)
        .where('fecha_creacion', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio))
        .get();

    double totalVentas = 0;
    int totalPedidos = 0;
    int pedidosPagados = 0;
    int pedidosPendientes = 0;
    double totalPendiente = 0;

    for (final doc in snap.docs) {
      final data = doc.data();
      final estado = data['estado'] ?? '';
      if (estado == 'cancelado' || estado == 'borrador' || estado == 'enviado') continue;

      final monto = (data['total_final_bs'] ?? data['total_bs'] ?? 0).toDouble();
      totalVentas += monto;
      totalPedidos++;

      if (estado == 'entregado' || estado == 'finalizado' || estado == 'pagoConfirmado' || estado == 'procesadoEnCaja') {
        pedidosPagados++;
      } else {
        pedidosPendientes++;
        totalPendiente += monto;
      }
    }

    final caja = await getCajaAbierta(socioId);
    final saldoInicial = caja?.saldoInicialBs ?? 0;

    return FlujoResumen(
      saldoInicial: saldoInicial,
      totalVentas: totalVentas,
      totalPedidos: totalPedidos,
      pedidosPagados: pedidosPagados,
      pedidosPendientes: pedidosPendientes,
      totalPendiente: totalPendiente,
      saldoEsperado: saldoInicial + totalVentas,
    );
  }

  Future<List<CajaApertura>> getHistorialCajas(String socioId, {int limit = 20}) async {
    try {
      final snap = await _cajasRef
          .where('socio_id', isEqualTo: socioId)
          .orderBy('fecha_apertura', descending: true)
          .limit(limit)
          .get();
      return snap.docs
          .map((d) => CajaApertura.fromMap(d.data(), id: d.id))
          .toList();
    } catch (e) {
      debugPrint('Error getHistorialCajas: $e');
      return [];
    }
  }

  String _nombreEstado(String estado) {
    const nombres = {
      'pagoPendiente': 'Pago Pendiente',
      'pagoEnVerificacion': 'En Verificación',
      'pagoConfirmado': 'Pago Confirmado',
      'preparando': 'Preparando',
      'preparado': 'Preparado',
      'procesadoEnCaja': 'En Caja',
      'listoParaRetiro': 'Listo para Retiro',
      'asignadoADelivery': 'Asignado a Delivery',
      'enRuta': 'En Ruta',
      'entregado': 'Entregado',
      'finalizado': 'Finalizado',
      'cancelado': 'Cancelado',
      'pagoRechazado': 'Pago Rechazado',
    };
    return nombres[estado] ?? estado;
  }
}
