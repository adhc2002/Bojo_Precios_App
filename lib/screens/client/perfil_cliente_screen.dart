import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/session_service.dart';
import 'editar_perfil_cliente_screen.dart';
import 'login_cliente_screen.dart';

class PerfilClienteScreen extends StatefulWidget {
  /// Callback para volver cuando esta pantalla se muestra como una pestaña
  /// dentro de WelcomeScreen. En ese caso NO debemos hacer Navigator.pop(),
  /// porque PerfilClienteScreen no fue empujada como una ruta independiente.
  final VoidCallback? onBack;

  const PerfilClienteScreen({super.key, this.onBack});

  @override
  State<PerfilClienteScreen> createState() => _PerfilClienteScreenState();
}

class _PerfilClienteScreenState extends State<PerfilClienteScreen> {
  static const Color _bg = Color(0xFFF2F7F2);
  static const Color _card = Colors.white;
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkSoft = Color(0xFF64748B);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _orange = Color(0xFFEF6C00);

  String _cedula = '';
  String _nombre = '';
  String _celular = '';
  String _direccion = '';
  String _zonaNombre = '';
  String _ubicacionLink = '';
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargarPerfil();
  }

  Future<void> _cargarPerfil() async {
    final session = SessionService();
    final cedula = session.clienteCedula;

    if (cedula.isEmpty) {
      setState(() => _cargando = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .get()
          .timeout(const Duration(seconds: 8));

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        setState(() {
          _cedula = cedula;
          _nombre = data['nombre'] ?? '';
          _celular = data['celular'] ?? '';
          _direccion = data['direccion'] ?? '';
          _zonaNombre = data['zona_nombre'] ?? '';
          _ubicacionLink = data['ubicacion_link'] ?? '';
          _cargando = false;
        });
      } else {
        setState(() {
          _cedula = cedula;
          _nombre = session.clienteNombre;
          _cargando = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando perfil: $e');
      setState(() {
        _cedula = cedula;
        _nombre = session.clienteNombre;
        _cargando = false;
      });
    }
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        child: Container(
          padding: const EdgeInsets.all(28),
          width: 320,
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
                child: Icon(Icons.logout_rounded, color: _orange, size: 26),
              ),
              const SizedBox(height: 16),
              Text(
                'Cerrar Sesión',
                style: GoogleFonts.philosopher(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '¿Estás seguro de que deseas\nsalir de tu cuenta?',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                    color: _inkSoft, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, false),
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text('CANCELAR',
                            style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: _inkSoft)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, true),
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: _orange,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text('SALIR',
                            style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: Colors.white)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmar != true) return;

    // Cerrar sesión: limpia estado y notifica listeners INMEDIATAMENTE.
    // Los sign-outs de Firebase/Google se hacen en background.
    await SessionService().logoutCliente();

    // Volver a la pestaña Inicio. SessionService ya notificó a WelcomeScreen
    // (_nombreCliente = '' → rebuild → PerfilClienteScreen se reemplaza).
    // Llamamos onBack de todas formas para asegurar que la pestaña cambie.
    if (mounted) {
      if (widget.onBack != null) {
        widget.onBack!();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return ColoredBox(
        color: _bg,
        child: Center(
          child: CircularProgressIndicator(color: _green),
        ),
      );
    }

    if (_cedula.isEmpty) {
      return ColoredBox(
        color: _bg,
        child: Center(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_outline_rounded,
                color: _inkSoft, size: 64),
            const SizedBox(height: 16),
            Text('No has iniciado sesión',
                style: GoogleFonts.philosopher(
                    fontSize: 20, color: _ink, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Inicia sesión para ver tu perfil',
                style: GoogleFonts.dmSans(color: _inkSoft)),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                if (widget.onBack != null) {
                  widget.onBack!();
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const LoginClienteScreen()),
                  );
                }
              },
              child: Text('INICIAR SESIÓN',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
    }

    return ColoredBox(
      color: _bg,
      child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else {
                        Navigator.maybePop(context);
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
                      child: Icon(Icons.arrow_back_ios_new_rounded,
                          color: _ink, size: 18),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Mi Perfil',
                      style: GoogleFonts.philosopher(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const EditarPerfilClienteScreen()),
                      );
                      if (result == true) _cargarPerfil();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: _green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_rounded,
                              color: _green, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'Editar',
                            style: GoogleFonts.dmSans(
                              color: _green,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: _green.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          _nombre.isNotEmpty
                              ? _nombre[0].toUpperCase()
                              : '?',
                          style: GoogleFonts.philosopher(
                            color: _green,
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _nombre.isNotEmpty ? _nombre : 'Sin nombre',
                      style: GoogleFonts.philosopher(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cédula: $_cedula',
                      style: GoogleFonts.dmSans(
                          color: _inkSoft, fontSize: 13),
                    ),

                    const SizedBox(height: 28),

                    // Info card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Información de entrega',
                            style: GoogleFonts.philosopher(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _infoRow(Icons.phone_outlined, 'Celular',
                              _celular.isNotEmpty ? _celular : 'No registrado'),
                          const SizedBox(height: 12),
                          _infoRow(Icons.location_on_outlined, 'Dirección',
                              _direccion.isNotEmpty ? _direccion : 'No registrada'),
                          const SizedBox(height: 12),
                          _infoRow(Icons.map_outlined, 'Zona',
                              _zonaNombre.isNotEmpty ? _zonaNombre : 'No seleccionada'),
                          const SizedBox(height: 12),
                          _infoRow(
                            Icons.gps_fixed_rounded,
                            'Ubicación exacta',
                            _ubicacionLink.isNotEmpty ? 'Capturada' : 'No capturada (opcional)',
                            trailing: _ubicacionLink.isNotEmpty
                                ? GestureDetector(
                                    onTap: () {},
                                    child: Icon(Icons.open_in_new_rounded,
                                        color: _green, size: 18),
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Cerrar sesión
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _orange,
                          side: BorderSide(
                              color: _orange.withValues(alpha: 0.3)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _cerrarSesion,
                        child: Text(
                          'CERRAR SESIÓN',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value,
      {Widget? trailing}) {
    return Row(
      children: [
        Icon(icon, color: _green, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: GoogleFonts.dmSans(
                      fontSize: 11, color: _inkSoft)),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }
}
