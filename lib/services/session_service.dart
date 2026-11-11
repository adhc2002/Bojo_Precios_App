// Servicio centralizado de sesión para socio y cliente.
// Única fuente de verdad para estado de autenticación.

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart' as google_plugin;
import 'package:shared_preferences/shared_preferences.dart';

/// Tipo de usuario activo.
enum TipoUsuario { ninguno, cliente, socio }

/// Servicio singleton que centraliza la sesión de la app.
/// - Escucha cambios de FirebaseAuth (Google).
/// - Mantiene sesión local para login por cédula.
/// - Notifica a los listeners cuando la sesión cambia.
class SessionService extends ChangeNotifier {
  static final SessionService _instance = SessionService._internal();
  factory SessionService() => _instance;
  SessionService._internal();

  // ── Estado ──────────────────────────────────────────────────────────────────
  TipoUsuario _tipo = TipoUsuario.ninguno;
  String _clienteCedula = '';
  String _clienteNombre = '';
  String _socioId = '';
  String _socioNombre = '';
  String _socioRol = '';
  String _socioSede = '';
  List<String> _socioFunciones = <String>[];
  bool _deliveryHabilitado = false;
  bool _deliveryDisponible = false;
  bool _inicializado = false;

  // ── Redirect Google (Web) ──────────────────────────────────────────────────
  /// Completer que se resuelve cuando main.dart termina de procesar
  /// el redirect de Google. SplashScreen espera esto antes de navegar.
  final Completer<bool> redirectCompletado = Completer<bool>();

  // Getters
  TipoUsuario get tipo => _tipo;
  bool get isLoggedIn => _tipo != TipoUsuario.ninguno;
  bool get esCliente => _tipo == TipoUsuario.cliente;
  bool get esSocio => _tipo == TipoUsuario.socio;
  bool get inicializado => _inicializado;

  String get clienteCedula => _clienteCedula;
  String get clienteNombre => _clienteNombre;
  String get socioId => _socioId;
  String get socioNombre => _socioNombre;
  String get socioRol => _socioRol;
  String get socioSede => _socioSede;
  List<String> get socioFunciones => List.unmodifiable(_socioFunciones);
  bool get deliveryHabilitado => _deliveryHabilitado;
  bool get deliveryDisponible => _deliveryDisponible;
  bool tieneFuncion(String funcion) =>
      _socioFunciones.contains(funcion.toLowerCase());

  String get nombreParaMostrar {
    if (_tipo == TipoUsuario.cliente && _clienteNombre.isNotEmpty) {
      return _clienteNombre.split(' ').first;
    }
    if (_tipo == TipoUsuario.socio && _socioNombre.isNotEmpty) {
      return _socioNombre.split(' ').first;
    }
    return '';
  }

  // ── Inicialización ──────────────────────────────────────────────────────────
  /// Llamar una vez al arrancar la app (en main.dart o splash).
  Future<void> inicializar() async {
    if (_inicializado) return;
    _inicializado = true;

    // Firebase Auth termina de restaurar la sesión persistida antes de aceptar
    // una sesión de socio guardada localmente.
    try {
      await FirebaseAuth.instance.authStateChanges().first;
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();

    // Verificar socio
    final socioId = prefs.getString('asociadoId') ?? '';
    final socioNombre = prefs.getString('asociadoNombre') ?? '';
    if (socioId.isNotEmpty && socioNombre.isNotEmpty) {
      if (FirebaseAuth.instance.currentUser?.uid == socioId) {
        _tipo = TipoUsuario.socio;
        _socioId = socioId;
        _socioNombre = socioNombre;
        _socioRol = prefs.getString('asociadoRol') ?? '';
        _socioSede = prefs.getString('asociadoSede') ?? '';
        _socioFunciones =
            prefs.getStringList('asociadoFunciones') ??
            _legacyFunciones(_socioRol);
        _deliveryHabilitado =
            prefs.getBool('asociadoDeliveryHabilitado') ??
            _socioFunciones.contains('delivery');
        _deliveryDisponible =
            prefs.getBool('asociadoDeliveryDisponible') ?? false;
        notifyListeners();
        return;
      }

      await Future.wait([
        prefs.remove('isLoggedIn'),
        prefs.remove('asociadoId'),
        prefs.remove('asociadoNombre'),
        prefs.remove('asociadoRol'),
        prefs.remove('asociadoSede'),
        prefs.remove('asociadoFunciones'),
        prefs.remove('asociadoDeliveryHabilitado'),
        prefs.remove('asociadoDeliveryDisponible'),
      ]);
    }

    // Verificar cliente
    final clienteCedula = prefs.getString('cliente_cedula') ?? '';
    final clienteNombre = prefs.getString('cliente_nombre') ?? '';
    if (clienteCedula.isNotEmpty) {
      // La sesión local solo sirve si Firebase Auth también tiene sesión:
      // sin Auth, Firestore rechaza lecturas/escrituras con "permission
      // denied" (el cliente lo veía como "error de conexión").
      // Login por contraseña: uid == cédula. Login con Google: uid de Google
      // vinculado al perfil en clientes_app (cualquier uid autenticado sirve).
      final authUser = FirebaseAuth.instance.currentUser;
      if (authUser != null && authUser.uid.isNotEmpty) {
        _tipo = TipoUsuario.cliente;
        _clienteCedula = clienteCedula;
        _clienteNombre = clienteNombre;
        notifyListeners();
        return;
      }

      // Sin sesión Firebase válida: limpiar para forzar un login limpio.
      await Future.wait([
        prefs.remove('isLoggedIn'),
        prefs.remove('cliente_cedula'),
        prefs.remove('cliente_nombre'),
        prefs.remove('cliente_celular'),
        prefs.remove('cliente_direccion'),
        prefs.remove('cliente_zona'),
        prefs.remove('cliente_zona_nombre'),
        prefs.remove('cliente_email'),
        prefs.remove('cliente_fcm_token'),
        prefs.remove('cliente_ubicacion'),
      ]);
    }

    // Nadie logueado
    _tipo = TipoUsuario.ninguno;
    notifyListeners();
  }

  List<String> _legacyFunciones(String rol) {
    switch (rol.trim().toLowerCase()) {
      case 'caja':
      case 'cajero':
        return <String>['caja'];
      case 'delivery':
        return <String>['delivery'];
      case 'inventario':
      case 'asociado':
      default:
        return <String>['inventario'];
    }
  }

  // ── Login Socio ─────────────────────────────────────────────────────────────
  Future<void> loginSocio({
    required String id,
    required String nombre,
    required String rol,
    required String sede,
    List<String>? funciones,
    bool deliveryHabilitado = false,
    bool deliveryDisponible = false,
  }) async {
    if (FirebaseAuth.instance.currentUser?.uid != id) {
      throw StateError(
        'El socio debe iniciar una sesión Firebase válida primero.',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    final normalized = (funciones == null || funciones.isEmpty)
        ? _legacyFunciones(rol)
        : funciones
              .map((e) => e.trim().toLowerCase())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList();
    final effectiveDelivery =
        deliveryHabilitado || normalized.contains('delivery');
    final effectiveAvailable = effectiveDelivery && deliveryDisponible;

    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('asociadoId', id);
    await prefs.setString('asociadoNombre', nombre);
    await prefs.setString('asociadoRol', rol);
    await prefs.setString('asociadoSede', sede);
    await prefs.setStringList('asociadoFunciones', normalized);
    await prefs.setBool('asociadoDeliveryHabilitado', effectiveDelivery);
    await prefs.setBool('asociadoDeliveryDisponible', effectiveAvailable);

    _tipo = TipoUsuario.socio;
    _socioId = id;
    _socioNombre = nombre;
    _socioRol = rol;
    _socioSede = sede;
    _socioFunciones = normalized;
    _deliveryHabilitado = effectiveDelivery;
    _deliveryDisponible = effectiveAvailable;
    notifyListeners();
  }

  Future<void> actualizarDisponibilidadDelivery(bool disponible) async {
    if (!_deliveryHabilitado || _socioId.isEmpty) return;
    _deliveryDisponible = disponible;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('asociadoDeliveryDisponible', disponible);
    notifyListeners();
  }

  // ── Login Cliente ───────────────────────────────────────────────────────────
  Future<void> loginCliente({
    required String cedula,
    required Map<String, dynamic> data,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cliente_cedula', cedula);
    await prefs.setString('cliente_nombre', data['nombre'] ?? '');
    await prefs.setString('cliente_celular', data['celular'] ?? '');
    await prefs.setString('cliente_direccion', data['direccion'] ?? '');
    await prefs.setString('cliente_zona', data['zona_id'] ?? '');
    await prefs.setString('cliente_zona_nombre', data['zona_nombre'] ?? '');
    await prefs.setString('cliente_email', data['email'] ?? '');
    await prefs.setString('cliente_fcm_token', data['fcm_token'] ?? '');
    await prefs.setString('cliente_ubicacion', data['ubicacion_link'] ?? '');

    _tipo = TipoUsuario.cliente;
    _clienteCedula = cedula;
    _clienteNombre = data['nombre'] ?? '';
    notifyListeners();
  }

  // ── Cerrar sesión Socio ─────────────────────────────────────────────────────
  Future<void> logoutSocio() async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      debugPrint('SessionService: Firebase socio signOut error: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
    await prefs.remove('asociadoNombre');
    await prefs.remove('asociadoRol');
    await prefs.remove('asociadoId');
    await prefs.remove('asociadoSede');
    await prefs.remove('asociadoFunciones');
    await prefs.remove('asociadoDeliveryHabilitado');
    await prefs.remove('asociadoDeliveryDisponible');

    _tipo = TipoUsuario.ninguno;
    _socioId = '';
    _socioNombre = '';
    _socioRol = '';
    _socioSede = '';
    _socioFunciones = [];
    _deliveryHabilitado = false;
    _deliveryDisponible = false;
    notifyListeners();
  }

  // ── Cerrar sesión Cliente ───────────────────────────────────────────────────
  Future<void> logoutCliente() async {
    // 1. Resetear estado INMEDIATAMENTE y notificar para que la UI reaccione
    _tipo = TipoUsuario.ninguno;
    _clienteCedula = '';
    _clienteNombre = '';
    notifyListeners();

    // 2. Limpiar SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.remove('cliente_cedula'),
        prefs.remove('cliente_nombre'),
        prefs.remove('cliente_celular'),
        prefs.remove('cliente_direccion'),
        prefs.remove('cliente_zona'),
        prefs.remove('cliente_zona_nombre'),
        prefs.remove('cliente_email'),
        prefs.remove('cliente_fcm_token'),
      ]);
    } catch (e) {
      debugPrint('SessionService: prefs cleanup error: $e');
    }

    // 3. Cerrar Firebase Auth (fire-and-forget, no bloquear UI)
    FirebaseAuth.instance.signOut().catchError((e) {
      debugPrint('SessionService: Firebase signOut error: $e');
    });

    // 4. Cerrar Google (fire-and-forget)
    try {
      final google = google_plugin.GoogleSignIn.instance;
      google.signOut().catchError((e) {
        debugPrint('SessionService: Google signOut error: $e');
      });
    } catch (e) {
      debugPrint('SessionService: Google signOut init error: $e');
    }
  }

  // ── Recargar desde SharedPreferences ────────────────────────────────────────
  /// Relee las preferencias (útil después de un pushAndRemoveUntil
  /// que recrea la navegación).
  Future<void> recargar() async {
    _tipo = TipoUsuario.ninguno;
    _clienteCedula = '';
    _clienteNombre = '';
    _socioId = '';
    _socioNombre = '';
    _socioRol = '';
    _socioSede = '';
    _socioFunciones = [];
    _deliveryHabilitado = false;
    _deliveryDisponible = false;
    await inicializar();
  }

  // ── Procesar redirect de Google OAuth (Web) ─────────────────────────────────
  /// Llamar en main.dart DESPUÉS de inicializar() y ANTES de runApp().
  /// Procesa el retorno de signInWithRedirect() y almacena la sesión.
  /// Retorna true si se encontró y guardó un usuario.
  Future<bool> procesarRedirectGoogle() async {
    if (!kIsWeb) {
      debugPrint('[Session] redirect: no es web');
      if (!redirectCompletado.isCompleted) redirectCompletado.complete(false);
      return false;
    }
    if (isLoggedIn) {
      debugPrint('[Session] redirect: ya hay sesión');
      if (!redirectCompletado.isCompleted) redirectCompletado.complete(true);
      return false;
    }

    try {
      debugPrint('[Session] redirect: llamando getRedirectResult()...');
      final result = await FirebaseAuth.instance.getRedirectResult().timeout(
        const Duration(seconds: 10),
      );

      final user = result.user;
      debugPrint('[Session] redirect: user=${user?.uid}, email=${user?.email}');
      if (user == null) {
        debugPrint('[Session] redirect: sin resultado de redirect');
        if (!redirectCompletado.isCompleted) redirectCompletado.complete(false);
        return false;
      }

      // Buscar por UID
      debugPrint('[Session] redirect: buscando por uid=${user.uid}');
      final query = await FirebaseFirestore.instance
          .collection('clientes_app')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      debugPrint(
        '[Session] redirect: encontrados ${query.docs.length} docs por uid',
      );
      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        final cedula = query.docs.first.id;
        await loginCliente(cedula: cedula, data: data);
        debugPrint(
          '[Session] redirect: SESIÓN ESTABLECIDA para cedula=$cedula',
        );
        if (!redirectCompletado.isCompleted) redirectCompletado.complete(true);
        return true;
      }

      // Buscar por email
      if (user.email != null) {
        debugPrint('[Session] redirect: buscando por email=${user.email}');
        final byEmail = await FirebaseFirestore.instance
            .collection('clientes_app')
            .where('email', isEqualTo: user.email)
            .limit(1)
            .get();

        debugPrint(
          '[Session] redirect: encontrados ${byEmail.docs.length} docs por email',
        );
        if (byEmail.docs.isNotEmpty) {
          final data = byEmail.docs.first.data();
          final cedula = byEmail.docs.first.id;
          if ((data['uid'] ?? '').isEmpty) {
            await FirebaseFirestore.instance
                .collection('clientes_app')
                .doc(cedula)
                .update({'uid': user.uid});
          }
          await loginCliente(cedula: cedula, data: data);
          debugPrint(
            '[Session] redirect: SESIÓN ESTABLECIDA (email) para cedula=$cedula',
          );
          if (!redirectCompletado.isCompleted)
            redirectCompletado.complete(true);
          return true;
        }
      }

      // Cliente nuevo
      debugPrint('[Session] redirect: usuario nuevo, guardando pending');
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('google_pending_uid', user.uid);
      await prefs.setString('google_pending_email', user.email ?? '');
      await prefs.setString('google_pending_nombre', user.displayName ?? '');
      if (!redirectCompletado.isCompleted) redirectCompletado.complete(false);
      return false;
    } catch (e) {
      debugPrint('[Session] redirect: ERROR: $e');
      if (!redirectCompletado.isCompleted) redirectCompletado.complete(false);
      return false;
    }
  }
}
