import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';

class EditarPerfilClienteScreen extends StatefulWidget {
  const EditarPerfilClienteScreen({super.key});

  @override
  State<EditarPerfilClienteScreen> createState() =>
      _EditarPerfilClienteScreenState();
}

class _EditarPerfilClienteScreenState extends State<EditarPerfilClienteScreen> {
  static const Color _bg = Color(0xFFF2F7F2);
  static const Color _card = Colors.white;
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkSoft = Color(0xFF64748B);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _orange = Color(0xFFEF6C00);
  static const Color _red = Color(0xFFD75B5B);

  bool _cargando = false;
  bool _cargandoGPS = false;
  bool _gpsCapturado = false;

  final _nombreCtrl = TextEditingController();
  final _celularCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _ubicacionCtrl = TextEditingController();

  String _cedula = '';
  String _zonaId = '';
  String _zonaNombre = '';
  List<Map<String, dynamic>> _zonas = [];

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _celularCtrl.dispose();
    _direccionCtrl.dispose();
    _ubicacionCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    _cedula = prefs.getString('cliente_cedula') ?? '';

    if (_cedula.isEmpty) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(_cedula)
          .get()
          .timeout(const Duration(seconds: 8));

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        setState(() {
          _nombreCtrl.text = data['nombre'] ?? '';
          _celularCtrl.text = data['celular'] ?? '';
          _direccionCtrl.text = data['direccion'] ?? '';
          _ubicacionCtrl.text = data['ubicacion_link'] ?? '';
          _zonaId = data['zona_id'] ?? '';
          _zonaNombre = data['zona_nombre'] ?? '';
          _gpsCapturado = (_ubicacionCtrl.text).isNotEmpty;
        });
      }
    } catch (e) {
      debugPrint('Error cargando datos: $e');
    }

    await _cargarZonas();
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
  // GPS
  // ===========================================================================
  Future<void> _obtenerUbicacion() async {
    setState(() => _cargandoGPS = true);

    try {
      bool servicioHabilitado = await Geolocator.isLocationServiceEnabled();
      if (!servicioHabilitado) {
        setState(() => _cargandoGPS = false);
        _snack('Activa los servicios de ubicación', _orange);
        return;
      }

      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
        if (permiso == LocationPermission.denied) {
          setState(() => _cargandoGPS = false);
          _snack('Permiso de ubicación denegado', _red);
          return;
        }
      }

      if (permiso == LocationPermission.deniedForever) {
        setState(() => _cargandoGPS = false);
        _snack('Permiso denegado permanentemente. Actívalo en ajustes.', _red);
        return;
      }

      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      ).timeout(const Duration(seconds: 25));

      final link =
          'https://www.google.com/maps/search/?api=1&query=${posicion.latitude},${posicion.longitude}';

      setState(() {
        _ubicacionCtrl.text = link;
        _gpsCapturado = true;
        _cargandoGPS = false;
      });

      await prefsSet('cliente_ubicacion', link);
      _snack('Ubicación capturada', _green);
    } on TimeoutException {
      setState(() => _cargandoGPS = false);
      _snack('Tiempo agotado buscando satélites. Intenta de nuevo.', _orange);
    } catch (e) {
      setState(() => _cargandoGPS = false);
      _snack(
        'No se pudo obtener la ubicación. Revisa GPS y permisos.',
        _red,
      );
      debugPrint('GPS error: $e');
    }
  }

  Future<void> prefsSet(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  // ===========================================================================
  // GUARDAR
  // ===========================================================================
  Future<void> _guardarPerfil() async {
    final nombre = _nombreCtrl.text.trim();
    final celular = _celularCtrl.text.trim();
    final direccion = _direccionCtrl.text.trim();

    if (nombre.isEmpty) {
      _snack('Ingresa tu nombre', _red);
      return;
    }
    if (celular.isEmpty) {
      _snack('Ingresa tu celular', _red);
      return;
    }

    setState(() => _cargando = true);

    try {
      final updateData = {
        'nombre': nombre,
        'celular': celular,
        'direccion': direccion,
        'zona_id': _zonaId,
        'zona_nombre': _zonaNombre,
        'ubicacion_link': _ubicacionCtrl.text.trim(),
      };

      await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(_cedula)
          .update(updateData);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cliente_nombre', nombre);
      await prefs.setString('cliente_celular', celular);
      await prefs.setString('cliente_direccion', direccion);
      await prefs.setString('cliente_zona', _zonaId);
      await prefs.setString('cliente_zona_nombre', _zonaNombre);
      await prefs.setString('cliente_ubicacion', _ubicacionCtrl.text.trim());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Perfil actualizado',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.bold)),
            backgroundColor: _green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _cargando = false);
      _snack('Error al guardar', _red);
      debugPrint('Error guardando perfil: $e');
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
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.arrow_back_ios_new_rounded,
                          color: _ink, size: 18),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Editar Perfil',
                    style: GoogleFonts.philosopher(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: _ink,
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
                    GestureDetector(
                      onTap: _obtenerUbicacion,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: _green.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: _nombreCtrl.text.isNotEmpty
                              ? Text(
                                  _nombreCtrl.text[0].toUpperCase(),
                                  style: GoogleFonts.philosopher(
                                    color: _green,
                                    fontSize: 36,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : Icon(Icons.person_outline_rounded,
                                  color: _green, size: 36),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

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
                            'Datos personales',
                            style: GoogleFonts.philosopher(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 16),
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
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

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

                          GestureDetector(
                            onTap: _mostrarSelectorZona,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 16),
                              decoration: BoxDecoration(
                                color: _bg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      color: _inkSoft, size: 20),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _zonaNombre.isNotEmpty
                                          ? _zonaNombre
                                          : 'Zona de delivery',
                                      style: GoogleFonts.dmSans(
                                        color: _zonaNombre.isNotEmpty
                                            ? _ink
                                            : _inkSoft,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded,
                                      color: _inkSoft, size: 20),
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
                            maxLines: 2,
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Text(
                              'Caserío, calle, casa, referencia',
                              style: GoogleFonts.dmSans(
                                  color: _inkSoft, fontSize: 11),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // GPS (Opcional)
                          Text(
                            'Ubicación exacta (opcional)',
                            style: GoogleFonts.philosopher(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: _obtenerUbicacion,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 14),
                                    decoration: BoxDecoration(
                                      color: _gpsCapturado
                                          ? _green.withValues(alpha: 0.08)
                                          : _bg,
                                      borderRadius:
                                          BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _gpsCapturado
                                            ? _green.withValues(alpha: 0.3)
                                            : Colors.transparent,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        _cargandoGPS
                                            ? SizedBox(
                                                width: 18,
                                                height: 18,
                                                child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: _green),
                                              )
                                            : Icon(
                                                _gpsCapturado
                                                    ? Icons.gps_fixed_rounded
                                                    : Icons
                                                        .gps_not_fixed_rounded,
                                                color: _gpsCapturado
                                                    ? _green
                                                    : _inkSoft,
                                                size: 18,
                                              ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            _gpsCapturado
                                                ? 'Ubicación capturada'
                                                : 'Capturar mi GPS',
                                            style: GoogleFonts.dmSans(
                                              color: _gpsCapturado
                                                  ? _green
                                                  : _inkSoft,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Botones
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _inkSoft,
                                side: BorderSide(color: Colors.grey.shade300),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: Text('CANCELAR',
                                  style: GoogleFonts.dmSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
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
                              onPressed: _cargando ? null : _guardarPerfil,
                              child: _cargando
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2))
                                  : Text('GUARDAR',
                                      style: GoogleFonts.dmSans(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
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
                  child: Text('No hay zonas disponibles',
                      style: GoogleFonts.dmSans(color: _inkSoft)),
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
                            color:
                                _zonaId == zona['id'] ? _green : _inkSoft,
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
    int maxLines = 1,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      maxLines: maxLines,
      style: GoogleFonts.dmSans(color: _ink, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.dmSans(color: _inkSoft),
        prefixIcon: Icon(icon, color: _inkSoft, size: 20),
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
