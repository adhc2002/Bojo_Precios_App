// Helper para manejar visitor ID y sesión en web.
// Usa shared_preferences que funciona en todas las plataformas incluyendo web.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WebSessionHelper {
  static const String _visitorIdKey = 'bojo_visitor_id';

  /// Obtiene o crea un visitor ID persistente.
  /// En web, sobrevive refresh y cierre de navegador (localStorage via SharedPreferences).
  static Future<String> getOrCreateVisitorId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_visitorIdKey);
    if (existing != null && existing.isNotEmpty) return existing;

    final newId = _generateId();
    await prefs.setString(_visitorIdKey, newId);
    return newId;
  }

  /// Genera un ID único: w_<timestamp><random>
  static String _generateId() {
    final now = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final random = (DateTime.now().microsecondsSinceEpoch % 99999)
        .toString()
        .padLeft(5, '0');
    return 'w_$now$random';
  }

  /// Registra la visita en Firestore y configura listeners de salida.
  static Future<void> registrarVisita({
    required String nombreUsuario,
    required String versionApp,
  }) async {
    try {
      final visitorId = await getOrCreateVisitorId();
      final db = FirebaseFirestore.instance;

      await db.collection('web_visitas').doc(visitorId).set({
        'visitor_id': visitorId,
        'usuario': nombreUsuario,
        'version_app': versionApp,
        'activo': true,
        'ultima_conexion': FieldValue.serverTimestamp(),
        'ultima_salida': null,
        'visitas_totales': FieldValue.increment(1),
        'primera_visita': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 3));

      debugPrint('Visita web registrada: $visitorId');
    } catch (e) {
      debugPrint('Error registrando visita web: $e');
    }
  }

  /// Marca al usuario como inactivo (llamar al salir de la página).
  static Future<void> marcarSalida() async {
    try {
      final visitorId = await getOrCreateVisitorId();
      await FirebaseFirestore.instance
          .collection('web_visitas')
          .doc(visitorId)
          .update({
        'activo': false,
        'ultima_salida': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }
}
