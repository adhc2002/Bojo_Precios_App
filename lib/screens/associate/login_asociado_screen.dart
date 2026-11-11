import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/session_service.dart';

class LoginAsociadoScreen extends StatefulWidget {
  const LoginAsociadoScreen({super.key});

  @override
  State<LoginAsociadoScreen> createState() => _LoginAsociadoScreenState();
}

class _LoginAsociadoScreenState extends State<LoginAsociadoScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _green = Color(0xFF2E7D32);

  final _cedulaController = TextEditingController();
  final _pinController = TextEditingController();
  bool _ocultarPin = true;
  bool _cargando = false;

  @override
  void dispose() {
    _cedulaController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _mostrarMensaje(String mensaje, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: error ? Colors.redAccent : _green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _entrar() async {
    final cedula = _cedulaController.text.trim();
    final pin = _pinController.text.trim();
    if (cedula.isEmpty || pin.isEmpty) {
      _mostrarMensaje(
        'Ingresa la cédula y el PIN asignados por Admin.',
        error: true,
      );
      return;
    }

    setState(() => _cargando = true);
    try {
      final response = await FirebaseFunctions.instance
          .httpsCallable('iniciarSesionSocio')
          .call({'cedula': cedula, 'pin': pin})
          .timeout(const Duration(seconds: 25));
      final data = Map<String, dynamic>.from(response.data as Map);
      final token = data['token']?.toString() ?? '';
      final id = data['id']?.toString() ?? '';
      if (token.isEmpty || id.isEmpty) {
        throw StateError('El servidor no devolvió una sesión válida.');
      }

      final credential = await FirebaseAuth.instance
          .signInWithCustomToken(token)
          .timeout(const Duration(seconds: 15));
      if (credential.user?.uid != id) {
        await FirebaseAuth.instance.signOut();
        throw StateError('No se pudo verificar la identidad del asociado.');
      }

      final rawFunctions = data['funciones'];
      final functions = rawFunctions is List
          ? rawFunctions.map((value) => value.toString()).toList()
          : <String>[];
      await SessionService().loginSocio(
        id: id,
        nombre: data['nombre']?.toString() ?? 'Asociado',
        rol: data['rol']?.toString() ?? 'inventario',
        sede: data['sede']?.toString() ?? 'Sanare',
        funciones: functions,
        deliveryHabilitado: data['deliveryHabilitado'] == true,
        deliveryDisponible: data['deliveryDisponible'] == true,
      );

      if (mounted)
        Navigator.pushReplacementNamed(context, '/inventariador_dashboard');
    } on FirebaseFunctionsException catch (error) {
      final mensaje = switch (error.code) {
        'unauthenticated' =>
          'Cédula o PIN incorrectos, o el acceso está inactivo.',
        'permission-denied' =>
          'No tienes autorización para ingresar al portal de socios.',
        'resource-exhausted' =>
          error.message ?? 'Demasiados intentos. Espera 15 minutos.',
        'failed-precondition' =>
          'Admin debe migrar o restablecer tu PIN desde la sección Personal antes del primer acceso.',
        'unavailable' || 'deadline-exceeded' =>
          'No se pudo conectar. Revisa internet e inténtalo de nuevo.',
        _ => error.message ?? 'No se pudo iniciar sesión. Intenta de nuevo.',
      };
      _mostrarMensaje(mensaje, error: true);
      debugPrint('Login socio: ${error.code} ${error.message}');
    } catch (error) {
      _mostrarMensaje(
        'No se pudo iniciar sesión. Intenta de nuevo.',
        error: true,
      );
      debugPrint('Login socio error: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  InputDecoration _decoracion({
    required String etiqueta,
    required IconData icono,
    Widget? sufijo,
  }) => InputDecoration(
    labelText: etiqueta,
    prefixIcon: Icon(icono),
    suffixIcon: sufijo,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _green, width: 1.5),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton.filledTonal(
                      tooltip: 'Volver',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: _green.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.point_of_sale_rounded,
                        color: _green,
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Portal de socios',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.philosopher(
                      color: _text,
                      fontSize: width < 400 ? 30 : 36,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ingresa la cédula registrada en tu ficha y el PIN asignado por Admin.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(color: _muted, height: 1.45),
                  ),
                  const SizedBox(height: 26),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE2E8E4)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .05),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _cedulaController,
                          textCapitalization: TextCapitalization.characters,
                          textInputAction: TextInputAction.next,
                          decoration: _decoracion(
                            etiqueta: 'Cédula de identidad',
                            icono: Icons.badge_outlined,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _pinController,
                          obscureText: _ocultarPin,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) {
                            if (!_cargando) _entrar();
                          },
                          decoration: _decoracion(
                            etiqueta: 'PIN',
                            icono: Icons.lock_outline_rounded,
                            sufijo: IconButton(
                              tooltip: _ocultarPin
                                  ? 'Mostrar PIN'
                                  : 'Ocultar PIN',
                              onPressed: () =>
                                  setState(() => _ocultarPin = !_ocultarPin),
                              icon: Icon(
                                _ocultarPin
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: _cargando ? null : _entrar,
                            icon: _cargando
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded),
                            label: Text(
                              _cargando ? 'Verificando…' : 'Ingresar',
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: _green,
                              foregroundColor: Colors.white,
                              textStyle: GoogleFonts.dmSans(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Si es tu primer ingreso con este método, Admin debe migrar tu PIN desde la sección Personal.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(
                      color: _muted,
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
