import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../services/web_session_helper.dart';
import '../../services/session_service.dart';
import 'tutorial_notificaciones_ios.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  bool _navegacionIniciada = false;
  String _version = '';

  late AnimationController _pulseCtrl;

  static const Color _bg = Color(0xFF0F172A);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _orange = Color(0xFFEF6C00);

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _arranqueSeguroApp();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _arranqueSeguroApp() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {}

    try {
      await _registrarDispositivoSilencioso()
          .timeout(const Duration(seconds: 2));
    } catch (_) {}

    // Esperar a que SessionService esté inicializado
    final session = SessionService();    int intentos = 0;
    while (!session.inicializado && intentos < 50) {
      await Future.delayed(const Duration(milliseconds: 100));
      intentos++;
    }

    // Web: procesar el retorno de signInWithRedirect() de Google Sign-In.
    // Sin esto, cuando el popup está bloqueado y se usa redirect, la sesión
    // de Google queda sin procesar y "no deja iniciar sesión".
    if (kIsWeb && !session.isLoggedIn) {
      try {
        await session
            .procesarRedirectGoogle()
            .timeout(const Duration(seconds: 12));
      } catch (e) {
        debugPrint('Splash: error procesando redirect Google: $e');
      }
    }

    // Mínimo 1500ms para que se vea la animación
    await Future.delayed(const Duration(milliseconds: 1500));
    _navegarSiguientePantalla();
  }

  Future<void> _registrarDispositivoSilencioso() async {
    try {
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      final prefs = await SharedPreferences.getInstance();
      String usuario =
          prefs.getString('cliente_nombre') ?? "Cliente No Registrado";

      if (kIsWeb) {
        await WebSessionHelper.registrarVisita(
          nombreUsuario: usuario,
          versionApp: packageInfo.version,
        );
        return;
      }

      final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      String modelo = "Desconocido";
      String idUnico = "unknown_${DateTime.now().millisecondsSinceEpoch}";
      String os = "unknown";

      if (Platform.isAndroid) {
        AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
        modelo = "${androidInfo.brand} ${androidInfo.model}";
        idUnico = androidInfo.id;
        os = "Android";
      } else if (Platform.isIOS) {
        IosDeviceInfo iosInfo = await deviceInfo.iosInfo;
        modelo = "${iosInfo.name} ${iosInfo.model}";
        idUnico = iosInfo.identifierForVendor ??
            "ios_${DateTime.now().millisecondsSinceEpoch}";
        os = "iOS";
      }

      await FirebaseFirestore.instance
          .collection('dispositivos')
          .doc(idUnico)
          .set({
            'modelo': modelo,
            'os': os,
            'version_app': packageInfo.version,
            'usuario_actual': usuario,
            'ultima_conexion': FieldValue.serverTimestamp(),
            'activo': true,
          }, SetOptions(merge: true))
          .timeout(const Duration(seconds: 2));
    } catch (e) {
      debugPrint("Arranque offline detectado: $e");
    }
  }

  void _navegarSiguientePantalla() async {
    if (_navegacionIniciada) return;
    setState(() => _navegacionIniciada = true);

    final session = SessionService();
    bool tutorialIOSVisto = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      tutorialIOSVisto = prefs.getBool('tutorial_ios_visto') ?? false;
    } catch (_) {}

    if (mounted) {
      bool esIOS = false;
      if (kIsWeb) {
        final ua = Uri.base.toString().toLowerCase();
        esIOS = ua.contains('iphone') || ua.contains('ipad');
      } else if (Platform.isIOS) {
        esIOS = true;
      }

      final destino = session.esSocio
          ? '/inventariador_dashboard'
          : '/welcome';

      if (esIOS && !tutorialIOSVisto && !session.isLoggedIn) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => TutorialNotificacionesIOS(
              onComplete: () {
                Navigator.pushReplacementNamed(context, destino);
              },
            ),
          ),
        );
      } else {
        Navigator.pushReplacementNamed(context, destino);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isWide = size.width > 600;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topRight,
                  radius: 1.5,
                  colors: [
                    _green.withValues(alpha: 0.12),
                    _bg,
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            top: -size.width * 0.15,
            right: -size.width * 0.15,
            child: AnimatedBuilder(
              animation: _pulseCtrl,
              builder: (_, __) => Container(
                width: size.width * 0.5,
                height: size.width * 0.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _green.withValues(
                    alpha: 0.06 + (_pulseCtrl.value * 0.04),
                  ),
                ),
              ),
            ),
          ),

          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: isWide ? 100 : 80,
                  height: isWide ? 100 : 80,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _green,
                    borderRadius: BorderRadius.circular(isWide ? 26 : 22),
                    boxShadow: [
                      BoxShadow(
                        color: _green.withValues(alpha: 0.4),
                        blurRadius: 30,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/images/huacal.png',
                    color: Colors.white,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.eco_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                )
                    .animate()
                    .scale(
                      duration: 800.ms,
                      curve: Curves.elasticOut,
                    )
                    .fadeIn(duration: 400.ms),

                const SizedBox(height: 28),

                // Marca
                Text(
                  'MIBOJO',
                  style: GoogleFonts.philosopher(
                    fontSize: isWide ? 44 : 36,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 5,
                    color: Colors.white,
                  ),
                )
                    .animate()
                    .fadeIn(delay: 300.ms, duration: 600.ms)
                    .slideY(
                      begin: 0.2,
                      end: 0,
                      curve: Curves.easeOut,
                      duration: 600.ms,
                    ),

                const SizedBox(height: 10),

                // Subtitulo
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'APARTADO  ·  DELIVERY  ·  SOLIDARIDAD',
                    style: GoogleFonts.dmSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white60,
                      letterSpacing: 1.5,
                    ),
                  ),
                )
                    .animate()
                    .fadeIn(delay: 600.ms, duration: 500.ms)
                    .scale(
                      begin: const Offset(0.9, 0.9),
                      end: const Offset(1, 1),
                      duration: 500.ms,
                    ),

                const SizedBox(height: 60),

                // Barra de progreso
                SizedBox(
                  width: isWide ? 200 : 140,
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          backgroundColor: Colors.white10,
                          color: _orange,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_version.isNotEmpty)
                        Text(
                          'v$_version',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: Colors.white24,
                          ),
                        ),
                    ],
                  ),
                )
                    .animate()
                    .fadeIn(delay: 900.ms, duration: 400.ms),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
