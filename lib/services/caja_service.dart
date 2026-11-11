import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/caja_apertura.dart';

class CajaService {
  final _cajasRef = FirebaseFirestore.instance.collection('cajas_abiertas');
  final _asociadosRef = FirebaseFirestore.instance.collection('asociados');
  final _pedidosRef = FirebaseFirestore.instance.collection('pedidos');

  Future<CajaApertura?> getCajaAbierta(String socioId) async {
    try {
      final snap = await _cajasRef
          .where('socio_id', isEqualTo: socioId)
          .where('estado', isEqualTo: 'abierta')
          .limit(1)
          .get();

      if (snap.docs.isEmpty) return null;
      return CajaApertura.fromMap(
        snap.docs.first.data(),
        id: snap.docs.first.id,
      );
    } catch (e) {
      debugPrint('Error getCajaAbierta: $e');
      return null;
    }
  }

  Future<void> abrirCaja({
    required String socioId,
    required String socioNombre,
    required String sede,
    required double saldoInicialBs,
    String? observaciones,
  }) async {
    final existing = await getCajaAbierta(socioId);
    if (existing != null) throw Exception('Ya tienes una caja abierta');

    // Publicar solo los datos de pago necesarios en la caja abierta permite
    // que el cliente vea los medios de pago sin leer el perfil privado del socio.
    final asociado = await _asociadosRef.doc(socioId).get();
    final pagoMovil = asociado.data()?['pago_movil']?.toString() ?? '';

    final docRef = await _cajasRef.add({
      'socio_id': socioId,
      'socio_nombre': socioNombre,
      'sede': sede,
      'fecha_apertura': FieldValue.serverTimestamp(),
      'saldo_inicial_bs': saldoInicialBs,
      'estado': 'abierta',
      'observaciones_apertura': observaciones,
      'pago_movil': pagoMovil,
    });

    debugPrint('✅ Caja abierta: ${docRef.id}');
  }

  Future<Map<String, dynamic>> calcularTotales(String socioId) async {
    try {
      final now = DateTime.now();
      final inicioDia = DateTime(now.year, now.month, now.day);

      // Buscar por socio_id (nuevo formato) o operador_id (formato legacy)
      final snapSocio = await _pedidosRef
          .where('socio_id', isEqualTo: socioId)
          .where(
            'fecha_creacion',
            isGreaterThanOrEqualTo: Timestamp.fromDate(inicioDia),
          )
          .get();

      final snapOperador = await _pedidosRef
          .where('operador_id', isEqualTo: socioId)
          .where('fecha', isGreaterThanOrEqualTo: Timestamp.fromDate(inicioDia))
          .get();

      final allDocs = [...snapSocio.docs, ...snapOperador.docs];
      final seenIds = <String>{};

      double totalVentas = 0;
      int totalPedidos = 0;

      for (final doc in allDocs) {
        if (seenIds.contains(doc.id)) continue;
        seenIds.add(doc.id);

        final data = doc.data();
        final estado = data['estado'] ?? '';
        if (estado == 'cancelado') continue;

        totalVentas += (data['total_final_bs'] ?? data['total_bs'] ?? 0)
            .toDouble();
        totalPedidos++;
      }

      return {'total_ventas_bs': totalVentas, 'total_pedidos': totalPedidos};
    } catch (e) {
      debugPrint('Error calcularTotales: $e');
      return {'total_ventas_bs': 0.0, 'total_pedidos': 0};
    }
  }

  Future<void> cerrarCaja({
    required String cajaId,
    required double saldoRealBs,
    String? observaciones,
  }) async {
    final doc = await _cajasRef.doc(cajaId).get();
    if (!doc.exists) throw Exception('Caja no encontrada');

    final data = doc.data()!;
    final socioId = data['socio_id'] ?? '';
    final saldoInicial = (data['saldo_inicial_bs'] ?? 0).toDouble();

    final totales = await calcularTotales(socioId);
    final totalVentas = totales['total_ventas_bs'] as double;
    final totalPedidos = totales['total_pedidos'] as int;
    final saldoEsperado = saldoInicial + totalVentas;
    final diferencia = saldoRealBs - saldoEsperado;

    await _cajasRef.doc(cajaId).update({
      'estado': 'cerrada',
      'fecha_cierre': FieldValue.serverTimestamp(),
      'total_ventas_bs': totalVentas,
      'total_pedidos': totalPedidos,
      'saldo_real_bs': saldoRealBs,
      'diferencia_bs': diferencia,
      'observaciones_cierre': observaciones,
    });

    // No desactivar el asociado al cerrar caja: `activo` es el flag de
    // administración (aparecer en lista de login / delivery). Cerrar caja
    // solo cambia el estado de la caja.

    debugPrint('✅ Caja cerrada: $cajaId | Diferencia: $diferencia Bs');
  }

  Stream<List<CajaApertura>> cajasAbiertasEnVivo(String sede) {
    return _cajasRef
        .where('sede', isEqualTo: sede)
        .where('estado', isEqualTo: 'abierta')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => CajaApertura.fromMap(d.data(), id: d.id))
              .toList(),
        );
  }
}
