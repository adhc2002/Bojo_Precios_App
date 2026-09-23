import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'login_cliente_screen.dart';
import 'terminos_screen.dart';

class RegistroClienteScreen extends StatefulWidget {
  const RegistroClienteScreen({super.key});

  @override
  State<RegistroClienteScreen> createState() => _RegistroClienteScreenState();
}

class _RegistroClienteScreenState extends State<RegistroClienteScreen> {
  static const Color _bg = Color(0xFFF2F7F2);
  static const Color _card = Colors.white;
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkSoft = Color(0xFF64748B);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _red = Color(0xFFD75B5B);

  int _pasoActual = 1;
  bool _cargando = false;
  bool _ocultarPass = true;
  bool _ocultarPassConfirm = true;
  bool _aceptaTerminos = false;

  // Paso 1
  final _cedulaCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _passConfirmCtrl = TextEditingController();

  // Paso 2
  final _nombreCtrl = TextEditingController();
  final _celularCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  String _zonaId = '';
  String _zonaNombre = '';
  List<Map<String, dynamic>> _zonas = [];

  @override
  void initState() {
    super.initState();
    _cargarZonas();
  }

  @override
  void dispose() {
    _cedulaCtrl.dispose();
    _passCtrl.dispose();
    _passConfirmCtrl.dispose();
    _nombreCtrl.dispose();
    _celularCtrl.dispose();
    _direccionCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarZonas() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('delivery_zonas')
          .where('activo', isEqualTo: true)
          .get();
      if (mounted) {
        setState(() {
          _zonas = snap.docs
              .map((d) => {
                    'id': d.id,
                    'nombre': d.data()['nombre'] ?? '',
                  })
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Error cargando zonas: $e');
    }
  }

  // ===========================================================================
  // PASO 1: Validar cuenta
  // ===========================================================================
  Future<void> _continuarAlPaso2() async {
    final cedula = _cedulaCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    final passConfirm = _passConfirmCtrl.text.trim();

    if (cedula.isEmpty) {
      _snack('Ingresa tu cédula', _red);
      return;
    }
    if (pass.length < 6) {
      _snack('La contraseña debe tener mínimo 6 caracteres', _red);
      return;
    }
    if (pass != passConfirm) {
      _snack('Las contraseñas no coinciden', _red);
      return;
    }

    // Verificar que la cédula no esté registrada
    setState(() => _cargando = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .get();

      if (doc.exists) {
        setState(() => _cargando = false);
        _snack('Esta cédula ya está registrada', _red);
        return;
      }

      setState(() {
        _cargando = false;
        _pasoActual = 2;
      });
    } catch (e) {
      setState(() => _cargando = false);
      _snack('Error de conexión', _red);
    }
  }

  // ===========================================================================
  // PASO 2: Crear cuenta
  // ===========================================================================
  Future<void> _crearCuenta() async {
    final nombre = _nombreCtrl.text.trim();
    final celular = _celularCtrl.text.trim();
    final direccion = _direccionCtrl.text.trim();
    final cedula = _cedulaCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (nombre.isEmpty) {
      _snack('Ingresa tu nombre completo', _red);
      return;
    }
    if (celular.isEmpty) {
      _snack('Ingresa tu celular o WhatsApp', _red);
      return;
    }
    if (_zonaId.isEmpty) {
      _snack('Selecciona tu zona de delivery', _red);
      return;
    }
    if (direccion.isEmpty) {
      _snack('Ingresa tu dirección de entrega', _red);
      return;
    }
    if (!_aceptaTerminos) {
      _snack('Debes aceptar los términos y condiciones', _red);
      return;
    }

    setState(() => _cargando = true);

    try {
      final bytes = utf8.encode(pass);
      final hash = sha256.convert(bytes).toString();

      final userData = {
        'uid': '',
        'cedula': cedula,
        'nombre': nombre,
        'celular': celular,
        'direccion': direccion,
        'zona_id': _zonaId,
        'zona_nombre': _zonaNombre,
        'email': '',
        'contrasena_hash': hash,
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

      // Guardar sesión
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cliente_cedula', cedula);
      await prefs.setString('cliente_nombre', nombre);
      await prefs.setString('cliente_celular', celular);
      await prefs.setString('cliente_direccion', direccion);
      await prefs.setString('cliente_zona', _zonaId);
      await prefs.setString('cliente_zona_nombre', _zonaNombre);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('¡Cuenta creada! Bienvenido a Mi Bojo.',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.bold)),
            backgroundColor: _green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _cargando = false);
      _snack('Error al crear la cuenta. Intenta de nuevo.', _red);
      debugPrint('Registro error: $e');
    }
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text(msg, style: GoogleFonts.dmSans(fontWeight: FontWeight.bold)),
        backgroundColor: color,
      ),
    );
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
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
                      onTap: () => Navigator.pop(context),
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
                    _pasoActual == 1 ? 'Crear tu cuenta' : 'Cuéntanos',
                    style: GoogleFonts.philosopher(
                      color: _ink,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _pasoActual == 1
                        ? 'Empieza a hacer tu mercado'
                        : '¿Dónde te entregamos?',
                    style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 14),
                  ),
                  const SizedBox(height: 12),

                  // Indicador de pasos
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _stepDot(1),
                      const SizedBox(width: 8),
                      _stepDot(2),
                    ],
                  ),
                  const SizedBox(height: 28),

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
                    child: _pasoActual == 1
                        ? _buildPaso1()
                        : _buildPaso2(),
                  ),

                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('¿Ya tienes cuenta?',
                          style:
                              GoogleFonts.dmSans(color: _inkSoft, fontSize: 13)),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const LoginClienteScreen()),
                          );
                        },
                        child: Text(
                          'Iniciar sesión',
                          style: GoogleFonts.dmSans(
                            color: _green,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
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
      ),
    );
  }

  Widget _stepDot(int step) {
    final isActive = _pasoActual >= step;
    return Container(
      width: 32,
      height: 4,
      decoration: BoxDecoration(
        color: isActive ? _green : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  // ===========================================================================
  // PASO 1: Cuenta
  // ===========================================================================
  Widget _buildPaso1() {
    return Column(
      children: [
        _buildField(
          ctrl: _cedulaCtrl,
          label: 'Cédula de identidad',
          icon: Icons.badge_outlined,
          keyboard: TextInputType.number,
        ),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _passCtrl,
          label: 'Contraseña (mín. 6)',
          icon: Icons.lock_outline_rounded,
          obscure: _ocultarPass,
          suffix: GestureDetector(
            onTap: () => setState(() => _ocultarPass = !_ocultarPass),
            child: Icon(
              _ocultarPass
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: _inkSoft,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _passConfirmCtrl,
          label: 'Confirmar contraseña',
          icon: Icons.lock_outline_rounded,
          obscure: _ocultarPassConfirm,
          suffix: GestureDetector(
            onTap: () =>
                setState(() => _ocultarPassConfirm = !_ocultarPassConfirm),
            child: Icon(
              _ocultarPassConfirm
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: _inkSoft,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 24),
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
            onPressed: _cargando ? null : _continuarAlPaso2,
            child: _cargando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text(
                    'CONTINUAR',
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // PASO 2: Datos de entrega
  // ===========================================================================
  Widget _buildPaso2() {
    return Column(
      children: [
        _buildField(
          ctrl: _nombreCtrl,
          label: 'Nombre completo',
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _celularCtrl,
          label: 'Celular / WhatsApp',
          icon: Icons.phone_outlined,
          keyboard: TextInputType.phone,
        ),
        const SizedBox(height: 14),

        GestureDetector(
          onTap: _mostrarSelectorZona,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, color: _inkSoft, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _zonaNombre.isNotEmpty ? _zonaNombre : 'Zona de delivery',
                    style: GoogleFonts.dmSans(
                      color: _zonaNombre.isNotEmpty ? _ink : _inkSoft,
                      fontSize: 14,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: _inkSoft, size: 20),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Dirección
        _buildField(
          ctrl: _direccionCtrl,
          label: 'Dirección de entrega',
          icon: Icons.home_outlined,
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(
            'Caserío, calle, casa, referencia',
            style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 11),
          ),
        ),

        const SizedBox(height: 18),

        // Términos
        GestureDetector(
          onTap: () =>
              setState(() => _aceptaTerminos = !_aceptaTerminos),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: _aceptaTerminos ? _green : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _aceptaTerminos ? _green : _inkSoft,
                    width: 1.5,
                  ),
                ),
                child: _aceptaTerminos
                    ? const Icon(Icons.check, color: Colors.white, size: 14)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TerminosScreen()),
                  ),
                  child: Text(
                    'Acepto términos y condiciones',
                    style: GoogleFonts.dmSans(
                      color: _inkSoft,
                      fontSize: 12,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),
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
            onPressed: _cargando ? null : _crearCuenta,
            child: _cargando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text(
                    'CREAR MI CUENTA',
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
          ),
        ),
      ],
    );
  }

  void _mostrarSelectorZona() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Selecciona tu zona',
              style: GoogleFonts.philosopher(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: _ink,
              ),
            ),
            const SizedBox(height: 16),
            if (_zonas.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'No hay zonas disponibles',
                    style: GoogleFonts.dmSans(color: _inkSoft),
                  ),
                ),
              )
            else
              ...(_zonas.map((zona) => GestureDetector(
                    onTap: () {
                      setState(() {
                        _zonaId = zona['id'];
                        _zonaNombre = zona['nombre'];
                      });
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: _zonaId == zona['id']
                            ? _green.withValues(alpha: 0.08)
                            : _bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _zonaId == zona['id']
                              ? _green
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            color: _zonaId == zona['id'] ? _green : _inkSoft,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            zona['nombre'],
                            style: GoogleFonts.dmSans(
                              color: _ink,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ))),
            const SizedBox(height: 16),
          ],
        ),
      ),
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
