import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart' as google_plugin;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../helpers/password_helper.dart';
import '../../helpers/cliente_validation.dart';
import '../../helpers/whatsapp_helper.dart';
import '../../services/session_service.dart';
import 'registro_cliente_screen.dart';

class LoginClienteScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const LoginClienteScreen({super.key, this.onBack});

  @override
  State<LoginClienteScreen> createState() => _LoginClienteScreenState();
}

class _LoginClienteScreenState extends State<LoginClienteScreen> {
  static const Color _bg = Color(0xFFF2F7F2);
  static const Color _card = Colors.white;
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkSoft = Color(0xFF64748B);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _orange = Color(0xFFEF6C00);
  static const Color _red = Color(0xFFD75B5B);

  bool _cargando = false;
  bool _ocultarPass = true;
  String? _estadoGoogle;

  final _cedulaCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      final session = SessionService();
      if (session.isLoggedIn && session.esCliente) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, true);
        });
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _reanudarSesionGoogle();
      });
    }
  }

  /// Web: reanuda la sesión Google pendiente.
  /// 1) Si quedó un registro "pending" (usuario nuevo tras redirect), lo procesa.
  /// 2) Si Firebase Auth ya tiene un usuario con Google (p. ej. sesión iniciada
  ///    en la PC o retorno de redirect), completa el login sin pedir nada más.
  Future<void> _reanudarSesionGoogle() async {
    final prefs = await SharedPreferences.getInstance();
    final pendingUid = prefs.getString('google_pending_uid');
    if (pendingUid != null && pendingUid.isNotEmpty) {
      await _verificarPendingGoogle();
      return;
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final esGoogle = user.providerData.any(
        (p) => p.providerId == 'google.com',
      );
      if (!esGoogle) return;
      debugPrint('[Google] Reanudando sesión de Firebase: ${user.email}');
      await _procesarUsuarioGoogle(user);
    } catch (e) {
      debugPrint('[Google] Error reanudando sesión: $e');
    }
  }

  Future<void> _verificarPendingGoogle() async {
    final prefs = await SharedPreferences.getInstance();
    final pendingUid = prefs.getString('google_pending_uid');
    if (pendingUid == null || pendingUid.isEmpty) return;

    final pendingEmail = prefs.getString('google_pending_email') ?? '';
    final pendingNombre = prefs.getString('google_pending_nombre') ?? '';

    await prefs.remove('google_pending_uid');
    await prefs.remove('google_pending_email');
    await prefs.remove('google_pending_nombre');

    if (!mounted) return;
    setState(() => _estadoGoogle = 'procesando');
    await _procesarPendingGoogle(pendingUid, pendingEmail, pendingNombre);
  }

  Future<void> _procesarPendingGoogle(
    String uid,
    String email,
    String nombre,
  ) async {
    try {
      final query = await FirebaseFirestore.instance
          .collection('clientes_app')
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        final data = query.docs.first.data();
        final cedula = query.docs.first.id;
        await _guardarSesion(cedula, data);
        if (mounted) Navigator.pop(context, true);
        return;
      }

      // Buscar por email
      if (email.isNotEmpty) {
        final byEmail = await FirebaseFirestore.instance
            .collection('clientes_app')
            .where('email', isEqualTo: email)
            .limit(1)
            .get();

        if (byEmail.docs.isNotEmpty) {
          final data = byEmail.docs.first.data();
          final cedula = byEmail.docs.first.id;
          if ((data['uid'] ?? '').isEmpty) {
            await FirebaseFirestore.instance
                .collection('clientes_app')
                .doc(cedula)
                .update({'uid': uid});
          }
          await _guardarSesion(cedula, data);
          if (mounted) Navigator.pop(context, true);
          return;
        }
      }

      final cedula = await _solicitarCedulaDialog(nombre);
      if (cedula == null || cedula.isEmpty) {
        _onGoogleFinalizado();
        await FirebaseAuth.instance.signOut();
        return;
      }

      final existingDoc = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .get();

      if (existingDoc.exists) {
        final existingData = existingDoc.data()!;
        if ((existingData['uid'] ?? '').isEmpty) {
          await FirebaseFirestore.instance
              .collection('clientes_app')
              .doc(cedula)
              .update({'uid': uid});
        }
        final mergedData = {
          ...existingData,
          if (email.isNotEmpty) 'email': email,
        };
        await _guardarSesion(cedula, mergedData);
        if (mounted) Navigator.pop(context, true);
        return;
      }

      // Crear nuevo cliente
      final userData = {
        'uid': uid,
        'cedula': cedula,
        'nombre': nombre,
        'celular': '',
        'direccion': '',
        'zona_id': '',
        'zona_nombre': '',
        'email': email,
        'contrasena_hash': '',
        'fcm_token': '',
        'ubicacion_link': '',
        'latitud': '',
        'longitud': '',
        'fecha_registro': FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .set(userData);

      await _guardarSesion(cedula, userData);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _onGoogleFinalizado();
      _snack('Error procesando cuenta Google', _red);
      debugPrint('Error _procesarPendingGoogle: $e');
    }
  }

  @override
  void dispose() {
    _cedulaCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _onGoogleFinalizado() {
    if (mounted) setState(() => _estadoGoogle = null);
  }

  // ===========================================================================
  // LOGIN
  // ===========================================================================
  Future<void> _iniciarSesion() async {
    final identificador = _cedulaCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (identificador.isEmpty || pass.isEmpty) {
      _snack('Ingresa tu usuario o cédula y contraseña', _red);
      return;
    }

    setState(() => _cargando = true);

    try {
      final callable = FirebaseFunctions.instance.httpsCallable(
        'iniciarSesionCliente',
      );
      final result = await callable
          .call({
            'identificador': ClienteValidation.normalizarUsuario(identificador),
            'contrasena_hash': hashPassword(pass),
          })
          .timeout(const Duration(seconds: 25));
      final token = result.data['token']?.toString() ?? '';
      final cedula = result.data['cedula']?.toString() ?? '';
      if (token.isEmpty || cedula.isEmpty) {
        throw StateError('No se pudo validar la cuenta.');
      }
      await FirebaseAuth.instance
          .signInWithCustomToken(token)
          .timeout(const Duration(seconds: 15));
      final profile = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .get()
          .timeout(const Duration(seconds: 15));
      if (!profile.exists || profile.data() == null) {
        throw StateError('No se encontró el perfil de cliente.');
      }
      await _guardarSesion(cedula, profile.data()!);

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final message = switch (e) {
        FirebaseFunctionsException(code: 'unauthenticated') =>
          'Usuario o contraseña incorrectos.',
        FirebaseFunctionsException(code: 'invalid-argument') =>
          'Revisa el usuario o la contraseña e intenta de nuevo.',
        FirebaseFunctionsException(code: 'internal') =>
          'El servidor no pudo completar el acceso. Intenta de nuevo en unos segundos.',
        FirebaseFunctionsException(
          code: 'unavailable' || 'deadline-exceeded',
        ) ||
        TimeoutException() =>
          'La conexión tardó demasiado. Revisa internet e intenta de nuevo.',
        _ => 'No se pudo iniciar sesión. Intenta de nuevo.',
      };
      _snack(message, _red);
      debugPrint('Login error: $e');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _guardarSesion(String cedula, Map<String, dynamic> data) async {
    await SessionService().loginCliente(cedula: cedula, data: data);
  }

  // ===========================================================================
  // GOOGLE SIGN-IN (Corregido para Web móvil)
  // ===========================================================================
  Future<void> _iniciarConGoogle() async {
    setState(() => _estadoGoogle = 'iniciando');

    try {
      if (kIsWeb) {
        // Web: intentar popup primero (funciona en todos los navegadores modernos)
        setState(() => _estadoGoogle = 'procesando');
        final googleProvider = GoogleAuthProvider();
        try {
          final result = await FirebaseAuth.instance.signInWithPopup(
            googleProvider,
          );
          if (result.user != null) {
            await _procesarUsuarioGoogle(result.user!);
            return;
          }
        } catch (popupError) {
          debugPrint('[Google] Popup falló: $popupError');
          // Si popup falló (bloqueado), intentar redirect como fallback
          setState(() => _estadoGoogle = 'iniciando');
          await FirebaseAuth.instance.signInWithRedirect(googleProvider);
          return;
        }
      } else {
        // Móvil nativo
        final google_plugin.GoogleSignIn googleSignIn =
            google_plugin.GoogleSignIn.instance;
        await googleSignIn.initialize();
        final google_plugin.GoogleSignInAccount googleUser = await googleSignIn
            .authenticate();
        final scopes = ['email', 'profile'];
        final clientAuth = await googleUser.authorizationClient.authorizeScopes(
          scopes,
        );
        final googleAuth = googleUser.authentication;
        final OAuthCredential credential = GoogleAuthProvider.credential(
          idToken: googleAuth.idToken,
          accessToken: clientAuth.accessToken,
        );
        setState(() => _estadoGoogle = 'procesando');
        final result = await FirebaseAuth.instance.signInWithCredential(
          credential,
        );
        if (result.user != null) {
          await _procesarUsuarioGoogle(result.user!);
          return;
        }
      }

      _onGoogleFinalizado();
      _snack('No se pudo iniciar sesión con Google', _red);
    } catch (e) {
      _onGoogleFinalizado();
      if (e.toString().contains('cancelled') ||
          e.toString().contains('popup_closed_by_user')) {
        debugPrint('Google sign-in cancelled by user');
        return;
      }
      _snack('Error con Google. Intenta de nuevo.', _red);
      debugPrint('Google sign-in error: $e');
    }
  }

  // ===========================================================================
  // PROCESAR USUARIO GOOGLE (Lógica centralizada)
  // ===========================================================================
  Future<void> _procesarUsuarioGoogle(User user) async {
    try {
      if (mounted) setState(() => _estadoGoogle = 'procesando');

      await Future.any([
        _procesarUsuarioGoogleInterno(user),
        Future.delayed(const Duration(seconds: 30), () {
          throw Exception('timeout');
        }),
      ]);
    } catch (e) {
      _onGoogleFinalizado();
      if (e.toString().contains('timeout')) {
        _snack('La operación tardó demasiado. Intenta de nuevo.', _red);
      } else {
        _snack('Error procesando cuenta Google', _red);
      }
      debugPrint('Error _procesarUsuarioGoogle: $e');
    }
  }

  Future<void> _procesarUsuarioGoogleInterno(User user) async {
    // Buscar por UID
    final query = await FirebaseFirestore.instance
        .collection('clientes_app')
        .where('uid', isEqualTo: user.uid)
        .limit(1)
        .get();

    if (query.docs.isNotEmpty) {
      final data = query.docs.first.data();
      final cedula = query.docs.first.id;
      await _guardarSesion(cedula, data);
      if (mounted) Navigator.pop(context, true);
      return;
    }

    // Buscar por email. Esta consulta puede ser rechazada por las reglas de
    // Firestore (no se puede demostrar la propiedad de un filtro por email),
    // así que no abortamos el login: seguimos al paso de pedir la cédula.
    var byEmailDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    try {
      final byEmail = await FirebaseFirestore.instance
          .collection('clientes_app')
          .where('email', isEqualTo: user.email)
          .limit(1)
          .get();
      byEmailDocs = byEmail.docs;
    } on FirebaseException catch (e) {
      debugPrint('[Google] Búsqueda por email no permitida (${e.code}), '
          'se continúa con verificación por cédula.');
    }

    if (byEmailDocs.isNotEmpty) {
      final data = byEmailDocs.first.data();
      final cedula = byEmailDocs.first.id;
      if ((data['uid'] ?? '').isEmpty) {
        try {
          await FirebaseFirestore.instance
              .collection('clientes_app')
              .doc(cedula)
              .update({'uid': user.uid});
        } on FirebaseException catch (e) {
          debugPrint('[Google] No se pudo vincular uid al perfil: ${e.code}');
        }
      }
      await _guardarSesion(cedula, data);
      if (mounted) Navigator.pop(context, true);
      return;
    }

    // Usuario nuevo: solicitar cédula
    final cedula = await _solicitarCedulaDialog(user.displayName ?? '');
    if (cedula == null || cedula.isEmpty) {
      _onGoogleFinalizado();
      await FirebaseAuth.instance.signOut();
      return;
    }

    // Verificar que la cédula no esté registrada
    final existingDoc = await FirebaseFirestore.instance
        .collection('clientes_app')
        .doc(cedula)
        .get();

    if (existingDoc.exists) {
      final existingData = existingDoc.data()!;
      if ((existingData['uid'] ?? '').isEmpty) {
        await FirebaseFirestore.instance
            .collection('clientes_app')
            .doc(cedula)
            .update({'uid': user.uid});
      }
      final mergedData = {
        ...existingData,
        if (user.email != null) 'email': user.email,
      };
      await _guardarSesion(cedula, mergedData);
      if (mounted) Navigator.pop(context, true);
      return;
    }

    // Crear nuevo cliente
    final userData = {
      'uid': user.uid,
      'cedula': cedula,
      'nombre': user.displayName ?? '',
      'celular': '',
      'direccion': '',
      'zona_id': '',
      'zona_nombre': '',
      'email': user.email ?? '',
      'contrasena_hash': '',
      'fcm_token': '',
      'ubicacion_link': '',
      'latitud': '',
      'longitud': '',
      'fecha_registro': FieldValue.serverTimestamp(),
    };

    await FirebaseFirestore.instance
        .collection('clientes_app')
        .doc(cedula)
        .set(userData);

    await _guardarSesion(cedula, userData);
    if (mounted) Navigator.pop(context, true);
  }

  // ===========================================================================
  // RECUPERAR CONTRASEÑA (con verificación SMS)
  // ===========================================================================
  Future<void> _recuperarPorWhatsApp(String cedula) async {
    if (cedula.isEmpty) {
      _snack('Ingresa tu cédula primero', _red);
      return;
    }
    try {
      final doc = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('principal')
          .get();
      String numero = '';
      if (doc.exists && doc.data() != null) {
        final canales = doc.data()!['numeros_whatsapp'] as List<dynamic>?;
        if (canales != null && canales.isNotEmpty) {
          numero = canales.first['numero']?.toString() ?? '';
        }
      }
      if (numero.isEmpty) {
        _snack('No hay WhatsApp de soporte configurado', _red);
        return;
      }
      final numeroWa = normalizarTelefonoWhatsApp(numero);
      if (numeroWa.isEmpty) {
        _snack('Número de WhatsApp inválido', _red);
        return;
      }
      final mensaje = Uri.encodeComponent(
        'Hola, olvidé mi contraseña y necesito recuperar mi cuenta.\n'
        'Mi cédula es: *$cedula*',
      );
      final uri = Uri.parse('https://wa.me/$numeroWa?text=$mensaje');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _snack('No se pudo abrir WhatsApp', _red);
      }
    } catch (e) {
      debugPrint('Error recuperación WhatsApp: $e');
      _snack('Error al abrir WhatsApp', _red);
    }
  }

  void _mostrarDialogoRecuperar() {
    final cedulaCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool ocultarNew = true;
    bool ocultarConfirm = true;
    int paso = 1;
    String telefonoMasked = '';
    String verificationId = '';
    int? resendToken;

    void enviarCodigo(String telefono, String cedula) async {
      try {
        await FirebaseAuth.instance.verifyPhoneNumber(
          phoneNumber: telefono,
          forceResendingToken: resendToken,
          verificationCompleted: (PhoneAuthCredential credential) {},
          verificationFailed: (FirebaseAuthException e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Error al enviar código: ${e.message}',
                    style: GoogleFonts.dmSans(),
                  ),
                  backgroundColor: _red,
                ),
              );
            }
          },
          codeSent: (String vId, int? token) {
            verificationId = vId;
            resendToken = token;
          },
          codeAutoRetrievalTimeout: (String vId) {
            verificationId = vId;
          },
        );
      } catch (e) {
        debugPrint('Error enviando código SMS: $e');
      }
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          backgroundColor: _card,
          child: Container(
            padding: const EdgeInsets.all(28),
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.lock_reset_rounded,
                      color: _orange,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // PASO 1: Ingresar cédula
                  if (paso == 1) ...[
                    Text(
                      'Recuperar Contraseña',
                      style: GoogleFonts.philosopher(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ingresa tu cédula para verificar\ntu identidad',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(
                        color: _inkSoft,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _dialogField(
                      ctrl: cedulaCtrl,
                      hint: 'Tu cédula de identidad',
                      keyboard: TextInputType.number,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: _bg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'CANCELAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: _inkSoft,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () async {
                              final cedula = cedulaCtrl.text.trim();
                              if (cedula.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Ingresa tu cédula',
                                      style: GoogleFonts.dmSans(),
                                    ),
                                    backgroundColor: _red,
                                  ),
                                );
                                return;
                              }

                              try {
                                final doc = await FirebaseFirestore.instance
                                    .collection('clientes_app')
                                    .doc(cedula)
                                    .get();

                                if (!doc.exists || doc.data() == null) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'No existe cuenta con esta cédula',
                                        style: GoogleFonts.dmSans(),
                                      ),
                                      backgroundColor: _red,
                                    ),
                                  );
                                  return;
                                }

                                final data = doc.data()!;
                                final tel =
                                    (data['celular'] ?? data['telefono'] ?? '')
                                        .toString();
                                if (tel.isEmpty) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'No hay teléfono registrado. Contacta soporte.',
                                        style: GoogleFonts.dmSans(),
                                      ),
                                      backgroundColor: _red,
                                    ),
                                  );
                                  return;
                                }

                                // Enmascarar teléfono: ****5678
                                telefonoMasked = tel.length >= 4
                                    ? '****${tel.substring(tel.length - 4)}'
                                    : tel;

                                // Enviar código SMS
                                enviarCodigo(tel, cedula);

                                setDialogState(() => paso = 2);
                              } catch (e) {
                                debugPrint('Error verificando cédula: $e');
                              }
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: _orange,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'VERIFICAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () =>
                          _recuperarPorWhatsApp(cedulaCtrl.text.trim()),
                      child: Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFF25D366).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(
                              0xFF25D366,
                            ).withValues(alpha: 0.4),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.chat_rounded,
                              color: const Color(0xFF128C7E),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'RECUPERAR POR WHATSAPP',
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                color: const Color(0xFF128C7E),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // PASO 2: Ingresar código SMS
                  if (paso == 2) ...[
                    Text(
                      'Código de Verificación',
                      style: GoogleFonts.philosopher(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Enviamos un código de 6 dígitos a\n$telefonoMasked',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(
                        color: _inkSoft,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _dialogField(
                      ctrl: codeCtrl,
                      hint: 'Código de 6 dígitos',
                      keyboard: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () {
                        setDialogState(() => paso = 1);
                        codeCtrl.clear();
                      },
                      child: Text(
                        'Cambiar número',
                        style: GoogleFonts.dmSans(
                          color: _orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: _bg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'CANCELAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: _inkSoft,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () async {
                              final code = codeCtrl.text.trim();
                              if (code.length != 6) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Ingresa el código de 6 dígitos',
                                      style: GoogleFonts.dmSans(),
                                    ),
                                    backgroundColor: _red,
                                  ),
                                );
                                return;
                              }

                              try {
                                final credential = PhoneAuthProvider.credential(
                                  verificationId: verificationId,
                                  smsCode: code,
                                );
                                await credential;

                                // Código verificado, avanzar al paso 3
                                setDialogState(() => paso = 3);
                              } catch (e) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Código incorrecto',
                                      style: GoogleFonts.dmSans(),
                                    ),
                                    backgroundColor: _red,
                                  ),
                                );
                              }
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: _orange,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'VALIDAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  // PASO 3: Nueva contraseña
                  if (paso == 3) ...[
                    Text(
                      'Nueva Contraseña',
                      style: GoogleFonts.philosopher(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ingresa tu nueva contraseña',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(
                        color: _inkSoft,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _dialogField(
                      ctrl: newPassCtrl,
                      hint: 'Nueva contraseña (mín. 6)',
                      obscure: ocultarNew,
                      onToggle: () =>
                          setDialogState(() => ocultarNew = !ocultarNew),
                    ),
                    const SizedBox(height: 12),
                    _dialogField(
                      ctrl: confirmPassCtrl,
                      hint: 'Confirmar contraseña',
                      obscure: ocultarConfirm,
                      onToggle: () => setDialogState(
                        () => ocultarConfirm = !ocultarConfirm,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: _bg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'CANCELAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: _inkSoft,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () async {
                              final newPass = newPassCtrl.text.trim();
                              final confirmPass = confirmPassCtrl.text.trim();

                              if (newPass.length < 6) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Mínimo 6 caracteres',
                                      style: GoogleFonts.dmSans(),
                                    ),
                                    backgroundColor: _red,
                                  ),
                                );
                                return;
                              }
                              if (newPass != confirmPass) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Las contraseñas no coinciden',
                                      style: GoogleFonts.dmSans(),
                                    ),
                                    backgroundColor: _red,
                                  ),
                                );
                                return;
                              }

                              try {
                                final cedula = cedulaCtrl.text.trim();
                                final hash = hashPassword(newPass);

                                await FirebaseFirestore.instance
                                    .collection('clientes_app')
                                    .doc(cedula)
                                    .update({'contrasena_hash': hash});

                                if (context.mounted) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Contraseña actualizada. Ya puedes iniciar sesión.',
                                        style: GoogleFonts.dmSans(),
                                      ),
                                      backgroundColor: _green,
                                    ),
                                  );
                                }
                              } catch (e) {
                                debugPrint('Error recuperando contraseña: $e');
                              }
                            },
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: _orange,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                'RESTABLECER',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialogField({
    required TextEditingController ctrl,
    required String hint,
    TextInputType? keyboard,
    bool obscure = false,
    VoidCallback? onToggle,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      obscureText: obscure,
      style: GoogleFonts.dmSans(color: _ink, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.dmSans(color: Colors.grey.shade400),
        filled: true,
        fillColor: _bg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        suffixIcon: onToggle != null
            ? IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: _inkSoft,
                  size: 20,
                ),
                onPressed: onToggle,
              )
            : null,
      ),
    );
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
        ),
        backgroundColor: color,
      ),
    );
  }

  /// Dialog para solicitar cédula cuando el usuario se registra con Google.
  Future<String?> _solicitarCedulaDialog(String nombreGoogle) async {
    final ctrl = TextEditingController();
    String? resultado;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        child: Container(
          padding: const EdgeInsets.all(28),
          width: 340,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.badge_outlined, color: _green, size: 26),
                ),
                const SizedBox(height: 16),
                Text(
                  'Registro con Google',
                  style: GoogleFonts.philosopher(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Hola ${nombreGoogle.isNotEmpty ? nombreGoogle.split(' ').first : ''},\nIngresa tu cédula de identidad para\ncompletar el registro.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                    color: _inkSoft,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.firaCode(
                    fontSize: 18,
                    color: _ink,
                    letterSpacing: 2,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Ej: 12345678',
                    hintStyle: GoogleFonts.dmSans(color: Colors.grey.shade400),
                    filled: true,
                    fillColor: _bg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: _green, width: 1.5),
                    ),
                  ),
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) {
                      resultado = v.trim();
                      Navigator.pop(ctx);
                    }
                  },
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(ctx),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: _bg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'CANCELAR',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: _inkSoft,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (ctrl.text.trim().isNotEmpty) {
                            resultado = ctrl.text.trim();
                            Navigator.pop(ctx);
                          }
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: _green,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'CONTINUAR',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    ctrl.dispose();
    return resultado;
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    if (_estadoGoogle != null) {
      final mensaje = _estadoGoogle == 'iniciando'
          ? 'Iniciando sesión con Google...'
          : 'Conectando con Google...';

      return Scaffold(
        backgroundColor: _bg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.eco_rounded, color: _green, size: 32),
              ),
              const SizedBox(height: 24),
              Text(
                mensaje,
                style: GoogleFonts.philosopher(
                  color: _ink,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Espera un momento mientras completamos\nel inicio de sesión.',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  color: _inkSoft,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: _green,
                  strokeWidth: 2.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final content = ColoredBox(
      color: _bg,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: _ink,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(Icons.eco_rounded, color: _green, size: 32),
                ),
                const SizedBox(height: 20),
                Text(
                  'Bienvenido a',
                  style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 14),
                ),
                Text(
                  'Mi Bojo',
                  style: GoogleFonts.philosopher(
                    color: _ink,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 36),

                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildField(
                        ctrl: _cedulaCtrl,
                        label: 'Usuario o cédula',
                        icon: Icons.person_search_outlined,
                      ),
                      const SizedBox(height: 14),

                      _buildField(
                        ctrl: _passCtrl,
                        label: 'Contraseña',
                        icon: Icons.lock_outline_rounded,
                        obscure: _ocultarPass,
                        suffix: GestureDetector(
                          onTap: () =>
                              setState(() => _ocultarPass = !_ocultarPass),
                          child: Icon(
                            _ocultarPass
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_rounded,
                            color: _inkSoft,
                            size: 20,
                          ),
                        ),
                      ),

                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: _mostrarDialogoRecuperar,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '¿Olvidé mi contraseña?',
                              style: GoogleFonts.dmSans(
                                color: _orange,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _green,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: (_cargando || _estadoGoogle != null)
                              ? null
                              : _iniciarSesion,
                          child: _cargando
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  'INICIAR SESIÓN',
                                  style: GoogleFonts.dmSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Row(
                        children: [
                          Expanded(child: Divider(color: Colors.grey.shade300)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'o',
                              style: GoogleFonts.dmSans(
                                color: _inkSoft,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Expanded(child: Divider(color: Colors.grey.shade300)),
                        ],
                      ),

                      const SizedBox(height: 16),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _ink,
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: (_cargando || _estadoGoogle != null)
                              ? null
                              : _iniciarConGoogle,
                          icon: const Icon(
                            Icons.g_mobiledata_rounded,
                            size: 24,
                          ),
                          label: Text(
                            'Continuar con Google',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _green.withValues(alpha: 0.22)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _green,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_add_alt_1_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿Primera vez en Mi Bojó?',
                              style: GoogleFonts.dmSans(
                                color: _ink,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Crea tu cuenta para pedir a domicilio',
                              style: GoogleFonts.dmSans(
                                color: _inkSoft,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegistroClienteScreen(),
                          ),
                        ),
                        child: Text(
                          'CREAR',
                          style: GoogleFonts.dmSans(
                            color: _green,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (widget.onBack != null) return content;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(child: content),
    );
  }

  Widget _buildField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    TextInputType? keyboard,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      obscureText: obscure,
      style: GoogleFonts.dmSans(color: _ink, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.dmSans(color: _inkSoft),
        prefixIcon: Icon(icon, color: _inkSoft, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: _bg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: _green, width: 1.5),
        ),
      ),
    );
  }
}
