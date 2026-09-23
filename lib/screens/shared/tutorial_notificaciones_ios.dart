import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class TutorialNotificacionesIOS extends StatefulWidget {
  final VoidCallback onComplete;
  const TutorialNotificacionesIOS({super.key, required this.onComplete});

  @override
  State<TutorialNotificacionesIOS> createState() =>
      _TutorialNotificacionesIOSState();
}

class _TutorialNotificacionesIOSState extends State<TutorialNotificacionesIOS> {
  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _tp = Color(0xFF0F172A);
  static const _tm = Color(0xFF737B74);
  static const _bd = Color(0xFFE2E8E4);
  static const _pri = Color(0xFF2E7D32);

  int _pasoActual = 0;
  bool _permisosOtorgados = false;
  bool _verificando = false;
  bool _esIOS = false;
  bool _esPWA = false;

  @override
  void initState() {
    super.initState();
    _detectarPlataforma();
  }

  void _detectarPlataforma() {
    if (kIsWeb) {
      final userAgent = Uri.base.toString().toLowerCase();
      final isIOS = userAgent.contains('iphone') || userAgent.contains('ipad');
      _esIOS = isIOS;
      _esPWA = false;
    } else {
      _esIOS = Platform.isIOS;
    }
  }

  bool get _mostrarSoloPermisos => _esIOS && _esPWA;

  Future<void> _verificarPermisos() async {
    setState(() => _verificando = true);
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permisosOtorgados =
          settings.authorizationStatus == AuthorizationStatus.authorized;
    } catch (e) {
      _permisosOtorgados = false;
    }
    setState(() => _verificando = false);
  }

  Future<void> _completar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tutorial_ios_visto', true);
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    if (!_esIOS) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onComplete());
      return const SizedBox.shrink();
    }

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: _mostrarSoloPermisos
            ? _buildSoloPermisos()
            : _buildTutorialCompleto(),
      ),
    );
  }

  Widget _buildSoloPermisos() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: _pri.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_active_rounded,
                color: _pri, size: 40),
          ).animate().scale(curve: Curves.easeOutBack),
          const SizedBox(height: 24),
          Text('Activar Notificaciones',
              style: GoogleFonts.philosopher(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: _tp)),
          const SizedBox(height: 12),
          Text(
            'Para recibir avisos de tus pedidos en tiempo real, necesitamos permiso para enviarte notificaciones.',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(color: _tm, fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 32),
          if (_verificando)
            const CircularProgressIndicator(color: _pri)
          else if (!_permisosOtorgados)
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await _verificarPermisos();
                  if (_permisosOtorgados) {
                    _completar();
                  }
                },
                icon: const Icon(Icons.notifications_rounded, size: 20),
                label: Text('ACTIVAR NOTIFICACIONES',
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.bold, fontSize: 15)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _pri,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            )
          else ...[
            Icon(Icons.check_circle_rounded, color: _pri, size: 48),
            const SizedBox(height: 12),
            Text('¡Notificaciones activadas!',
                style: GoogleFonts.dmSans(
                    color: _pri, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _completar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _pri,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text('CONTINUAR',
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          TextButton(
            onPressed: _completar,
            child: Text('Omitir por ahora',
                style: GoogleFonts.dmSans(color: _tm)),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialCompleto() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          Container(
            width: 70,
            height: 70,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0284C7).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.phone_iphone_rounded,
                color: Color(0xFF0284C7), size: 32),
          ).animate().scale(curve: Curves.easeOutBack),
          const SizedBox(height: 20),
          Text('Configurar en iPhone',
              style: GoogleFonts.philosopher(
                  fontSize: 26, fontWeight: FontWeight.bold, color: _tp)),
          const SizedBox(height: 8),
          Text(
            'Para recibir notificaciones en tu iPhone, sigue estos pasos:',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(color: _tm, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 30),
          _buildPasos(),
          const SizedBox(height: 24),
          _buildPasoActual(),
          const SizedBox(height: 30),
          _buildNavegacion(),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildPasos() {
    final pasos = [
      {'icono': Icons.add_rounded, 'titulo': 'Añadir al Inicio'},
      {'icono': Icons.share_rounded, 'titulo': 'Compartir'},
      {'icono': Icons.add_to_home_screen_rounded, 'titulo': 'Pantalla de Inicio'},
      {'icono': Icons.notifications_active_rounded, 'titulo': 'Permisos'},
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(pasos.length, (i) {
        final activo = i <= _pasoActual;
        final actual = i == _pasoActual;
        return Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: activo ? _pri : _bd,
                shape: BoxShape.circle,
                border: actual ? Border.all(color: _pri, width: 2) : null,
              ),
              child: Icon(pasos[i]['icono'] as IconData,
                  color: activo ? Colors.white : _tm, size: 20),
            ),
            if (i < pasos.length - 1)
              Container(
                width: 30,
                height: 2,
                color: i < _pasoActual ? _pri : _bd,
              ),
          ],
        );
      }),
    );
  }

  Widget _buildPasoActual() {
    switch (_pasoActual) {
      case 0:
        return _buildPaso(
          paso: 1,
          titulo: 'Toca el botón Compartir',
          descripcion:
              'En Safari, toca el botón de compartir (cuadro con flecha hacia arriba) en la barra inferior.',
          imagen: Icons.ios_share_rounded,
        );
      case 1:
        return _buildPaso(
          paso: 2,
          titulo: 'Selecciona "Añadir a pantalla de inicio"',
          descripcion:
              'Desplázate hacia abajo y toca "Añadir a pantalla de inicio". Nombre: "Mi Bojó".',
          imagen: Icons.add_to_home_screen_rounded,
        );
      case 2:
        return _buildPaso(
          paso: 3,
          titulo: 'Confirma "Añadir"',
          descripcion:
              'Toca "Añadir" en la esquina superior derecha. Ahora Mi Bojó aparece en tu pantalla de inicio.',
          imagen: Icons.check_circle_outline_rounded,
        );
      case 3:
        return _buildPaso(
          paso: 4,
          titulo: 'Activa las notificaciones',
          descripcion:
              'Al abrir Mi Bojó desde tu pantalla de inicio, te pedirá permiso para notificaciones. Toca "Permitir".',
          imagen: Icons.notifications_active_rounded,
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildPaso({
    required int paso,
    required String titulo,
    required String descripcion,
    required IconData imagen,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _bd),
      ),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: _pri.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(imagen, color: _pri, size: 36),
          ),
          const SizedBox(height: 16),
          Text('Paso $paso', style: GoogleFonts.dmSans(color: _pri, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(titulo,
              textAlign: TextAlign.center,
              style: GoogleFonts.dmSans(
                  color: _tp, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 8),
          Text(descripcion,
              textAlign: TextAlign.center,
              style: GoogleFonts.dmSans(color: _tm, fontSize: 14, height: 1.4)),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildNavegacion() {
    final esUltimo = _pasoActual == 3;

    return Row(
      children: [
        if (_pasoActual > 0)
          Expanded(
            child: OutlinedButton(
              onPressed: () => setState(() => _pasoActual--),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _bd),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: Text('ANTERIOR',
                  style: GoogleFonts.dmSans(
                      color: _tm, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ),
        if (_pasoActual > 0) const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: () async {
              if (esUltimo) {
                await _verificarPermisos();
                _completar();
              } else {
                setState(() => _pasoActual++);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _pri,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: Text(
              esUltimo ? 'FINALIZAR' : 'SIGUIENTE',
              style:
                  GoogleFonts.dmSans(fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}
