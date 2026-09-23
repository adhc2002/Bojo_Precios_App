import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';

class DispositivoService {
  final _dispositivosRef = FirebaseFirestore.instance.collection('dispositivos');

  Future<void> registrarDispositivo({
    required String usuarioId,
    required String usuarioTipo,
    required String usuarioNombre,
  }) async {
    try {
      final messaging = FirebaseMessaging.instance;

      String? token;
      try {
        token = await messaging.getToken().timeout(
          const Duration(seconds: 5),
          onTimeout: () => null,
        );
      } catch (_) {
        token = null;
      }

      if (token == null || token.isEmpty) return;

      String deviceId;
      String modelo = 'Web';
      String os = 'web';

      if (kIsWeb) {
        deviceId = 'web_${usuarioId}_${token.substring(0, 8)}';
      } else {
        final deviceInfo = DeviceInfoPlugin();
        if (Platform.isAndroid) {
          final androidInfo = await deviceInfo.androidInfo;
          modelo = '${androidInfo.brand} ${androidInfo.model}';
          os = 'Android';
          deviceId = androidInfo.id;
        } else if (Platform.isIOS) {
          final iosInfo = await deviceInfo.iosInfo;
          modelo = '${iosInfo.name} ${iosInfo.model}';
          os = 'iOS';
          deviceId = iosInfo.identifierForVendor ??
              'ios_${DateTime.now().millisecondsSinceEpoch}';
        } else {
          deviceId = 'unknown_${DateTime.now().millisecondsSinceEpoch}';
        }
      }

      await _dispositivosRef.doc(deviceId).set({
        'modelo': modelo,
        'os': os,
        'usuario_id': usuarioId,
        'usuario_tipo': usuarioTipo,
        'usuario_nombre': usuarioNombre,
        'fcm_token': token,
        'ultima_conexion': FieldValue.serverTimestamp(),
        'activo': true,
      }, SetOptions(merge: true));

      messaging.onTokenRefresh.listen((newToken) async {
        await _dispositivosRef.doc(deviceId).update({
          'fcm_token': newToken,
          'ultima_conexion': FieldValue.serverTimestamp(),
        });
      }).onError((e) {
        debugPrint('Error token refresh: $e');
      });

      debugPrint('Dispositivo registrado: $deviceId ($os - $modelo)');
    } catch (e) {
      debugPrint('Error registrarDispositivo: $e');
    }
  }

  Future<void> desactivarDispositivo(String usuarioId) async {
    try {
      final snap = await _dispositivosRef
          .where('usuario_id', isEqualTo: usuarioId)
          .get();

      for (final doc in snap.docs) {
        await doc.reference.update({
          'activo': false,
          'fcm_token': null,
        });
      }
    } catch (e) {
      debugPrint('Error desactivarDispositivo: $e');
    }
  }

  Future<List<String>> obtenerTokensDispositivos(String usuarioId) async {
    try {
      final snap = await _dispositivosRef
          .where('usuario_id', isEqualTo: usuarioId)
          .where('activo', isEqualTo: true)
          .get();

      return snap.docs
          .map((d) => (d.data()['fcm_token'] ?? '') as String)
          .where((t) => t.isNotEmpty)
          .toList();
    } catch (e) {
      debugPrint('Error obtenerTokensDispositivos: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> dispositivosDeUsuario(
      String usuarioId) async {
    try {
      final snap = await _dispositivosRef
          .where('usuario_id', isEqualTo: usuarioId)
          .orderBy('ultima_conexion', descending: true)
          .get();

      return snap.docs.map((d) => {
        'id': d.id,
        ...d.data(),
      }).toList();
    } catch (e) {
      debugPrint('Error dispositivosDeUsuario: $e');
      return [];
    }
  }
}
