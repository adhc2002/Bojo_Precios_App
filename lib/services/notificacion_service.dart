import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/notificacion.dart';

class NotificacionService {
  final _db = FirebaseFirestore.instance;
  final _notifRef = FirebaseFirestore.instance.collection('notificaciones');

  Future<void> crearNotificacion({
    required String usuarioId,
    required String usuarioTipo,
    required String titulo,
    required String cuerpo,
    TipoNotificacion tipo = TipoNotificacion.general,
    String? pedidoId,
    String? pedidoCodigo,
    Map<String, dynamic>? datosExtra,
  }) async {
    try {
      final notif = Notificacion(
        usuarioId: usuarioId,
        usuarioTipo: usuarioTipo,
        titulo: titulo,
        cuerpo: cuerpo,
        tipo: tipo,
        pedidoId: pedidoId,
        pedidoCodigo: pedidoCodigo,
        datosExtra: datosExtra,
      );

      await _notifRef.add(notif.toMap());
    } catch (e) {
      debugPrint('Error crearNotificacion: $e');
    }
  }

  Stream<List<Notificacion>> notificacionesEnVivo(String usuarioId) {
    return _notifRef
        .where('usuario_id', isEqualTo: usuarioId)
        .orderBy('fecha', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Notificacion.fromMap(
                  d.data(),
                  id: d.id,
                ))
            .toList());
  }

  Stream<List<Notificacion>> notificacionesPorDiaEnVivo(String usuarioId, DateTime dia) {
    final fechaDia = Notificacion.generarFechaDia(dia);
    return _notifRef
        .where('usuario_id', isEqualTo: usuarioId)
        .where('fecha_dia', isEqualTo: fechaDia)
        .orderBy('fecha', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Notificacion.fromMap(
                  d.data(),
                  id: d.id,
                ))
            .toList());
  }

  Future<List<Notificacion>> notificacionesPorDia(String usuarioId, DateTime dia) async {
    final fechaDia = Notificacion.generarFechaDia(dia);
    final snap = await _notifRef
        .where('usuario_id', isEqualTo: usuarioId)
        .where('fecha_dia', isEqualTo: fechaDia)
        .orderBy('fecha', descending: true)
        .get();
    return snap.docs
        .map((d) => Notificacion.fromMap(d.data(), id: d.id))
        .toList();
  }

  Stream<int> noLeidasEnVivo(String usuarioId) {
    return _notifRef
        .where('usuario_id', isEqualTo: usuarioId)
        .where('leida', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  Future<void> marcarComoLeida(String notificacionId) async {
    try {
      await _notifRef.doc(notificacionId).update({'leida': true});
    } catch (e) {
      debugPrint('Error marcarComoLeida: $e');
    }
  }

  Future<void> marcarTodasLeidas(String usuarioId) async {
    try {
      final snap = await _notifRef
          .where('usuario_id', isEqualTo: usuarioId)
          .where('leida', isEqualTo: false)
          .get();

      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'leida': true});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Error marcarTodasLeidas: $e');
    }
  }
}
