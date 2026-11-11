import 'dart:async';
import 'package:flutter/material.dart';
import '../../helpers/imagen_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

import '../../helpers/cliente_validation.dart';
import '../../helpers/password_helper.dart';
import '../../services/foto_perfil_service.dart';
import 'selector_ubicacion_cliente.dart';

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

  final _nombresCtrl = TextEditingController();
  final _apellidosCtrl = TextEditingController();
  final _cedulaCtrl = TextEditingController();
  final _usuarioCtrl = TextEditingController();
  final _celularCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _referenciaCtrl = TextEditingController();
  final _ubicacionCtrl = TextEditingController();
  final _passActualCtrl = TextEditingController();
  final _passNuevaCtrl = TextEditingController();
  final _passConfirmCtrl = TextEditingController();

  String _cedula = '';
  String _zonaId = '';
  String _zonaNombre = '';
  String _latitud = '';
  String _longitud = '';
  String _estado = '';
  String _municipio = '';
  String _parroquia = '';
  String _caserio = '';
  List<Map<String, dynamic>> _zonas = [];
  bool _ocultarPassActual = true;
  bool _ocultarPassNueva = true;
  bool _ocultarPassConfirm = true;
  bool _cambiandoPass = false;
  String _hashActual = '';
  String _usuarioOriginal = '';
  String _fotoPerfilUrl = '';
  XFile? _fotoSeleccionada;
  final _fotos = FotoPerfilService();

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _nombresCtrl.dispose();
    _apellidosCtrl.dispose();
    _cedulaCtrl.dispose();
    _usuarioCtrl.dispose();
    _celularCtrl.dispose();
    _emailCtrl.dispose();
    _direccionCtrl.dispose();
    _referenciaCtrl.dispose();
    _ubicacionCtrl.dispose();
    _passActualCtrl.dispose();
    _passNuevaCtrl.dispose();
    _passConfirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    _cedula = prefs.getString('cliente_cedula') ?? '';
    _cedulaCtrl.text = _cedula;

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
          final nombreGuardado = data['nombre']?.toString() ?? '';
          final partesNombre = nombreGuardado
              .trim()
              .split(RegExp(r'\s+'))
              .where((p) => p.isNotEmpty)
              .toList();
          final corte = partesNombre.length > 2
              ? (partesNombre.length / 2).ceil()
              : 1;
          _nombresCtrl.text =
              data['nombres']?.toString() ?? partesNombre.take(corte).join(' ');
          _apellidosCtrl.text =
              data['apellidos']?.toString() ??
              partesNombre.skip(corte).join(' ');
          _usuarioCtrl.text = data['usuario'] ?? '';
          _usuarioOriginal = ClienteValidation.normalizarUsuario(
            data['usuario_normalizado']?.toString() ??
                data['usuario']?.toString() ??
                '',
          );
          _fotoPerfilUrl = data['foto_perfil_url'] ?? '';
          _celularCtrl.text = data['celular'] ?? '';
          _emailCtrl.text = data['email'] ?? '';
          _direccionCtrl.text = data['direccion'] ?? '';
          _referenciaCtrl.text = data['referencia_entrega'] ?? '';
          _ubicacionCtrl.text = data['ubicacion_link'] ?? '';
          _zonaId = data['zona_id'] ?? '';
          _zonaNombre = data['zona_nombre'] ?? '';
          _latitud = data['latitud'] ?? '';
          _longitud = data['longitud'] ?? '';
          _estado = data['estado'] ?? '';
          _municipio = data['municipio'] ?? '';
          _parroquia = data['parroquia'] ?? '';
          _caserio = data['caserio'] ?? '';
          _hashActual = data['contrasena_hash'] ?? '';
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
              .map(
                (d) => {
                  'id': d.id,
                  'nombre': d.data()['nombre'] ?? '',
                  'estado': d.data()['estado'] ?? 'Lara',
                  'municipio': d.data()['municipio'] ?? 'Andrés Eloy Blanco',
                  'parroquia': d.data()['parroquia'] ?? 'Sanare',
                  'caserios': List<String>.from(
                    d.data()['caserios'] ?? const [],
                  ),
                },
              )
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Error cargando zonas: $e');
    }
  }

  Future<void> _seleccionarEnMapa() async {
    final resultado = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => SelectorUbicacionCliente(
          latitud: double.tryParse(_latitud),
          longitud: double.tryParse(_longitud),
          contextoZona: _contextoDeZona(),
        ),
      ),
    );
    if (resultado == null || !mounted) return;
    setState(() {
      _latitud = resultado['latitud']?.toString() ?? '';
      _longitud = resultado['longitud']?.toString() ?? '';
      _direccionCtrl.text = resultado['direccion']?.toString() ?? '';
      _estado = resultado['estado']?.toString() ?? '';
      _municipio = resultado['municipio']?.toString() ?? '';
      _parroquia = resultado['parroquia']?.toString() ?? '';
      _caserio = resultado['caserio']?.toString() ?? '';
      _ubicacionCtrl.text =
          'https://www.google.com/maps/search/?api=1&query=$_latitud,$_longitud';
    });
  }

  String _contextoDeZona() {
    final coincidencias = _zonas.where((z) => z['id'] == _zonaId);
    final zona = coincidencias.isEmpty ? null : coincidencias.first;
    return [
      zona?['caserios'] is List && (zona?['caserios'] as List).isNotEmpty
          ? (zona?['caserios'] as List).join(', ')
          : _caserio,
      zona?['parroquia'] ?? _parroquia,
      zona?['municipio'] ?? _municipio,
      zona?['estado'] ?? _estado,
      'Venezuela',
    ].where((v) => v.toString().trim().isNotEmpty).join(', ');
  }

  String _descripcionZona(Map<String, dynamic> zona) => [
    zona['parroquia'],
    zona['municipio'],
    zona['estado'],
  ].where((v) => v.toString().trim().isNotEmpty).join(' · ');

  // ===========================================================================
  // GUARDAR
  // ===========================================================================
  Future<void> _guardarPerfil() async {
    final nombres = _nombresCtrl.text.trim();
    final apellidos = _apellidosCtrl.text.trim();
    final nombre = '$nombres $apellidos'.trim();
    final usuario = ClienteValidation.normalizarUsuario(_usuarioCtrl.text);
    final celular = _celularCtrl.text.trim();
    final direccion = _direccionCtrl.text.trim();

    final errorNombre = ClienteValidation.nombresApellidos(nombres, apellidos);
    if (errorNombre != null) {
      _snack(errorNombre, _red);
      return;
    }
    final errorUsuario = ClienteValidation.usuario(usuario);
    if (errorUsuario != null) {
      _snack('Nombre de usuario: $errorUsuario', _red);
      return;
    }
    if (celular.isEmpty) {
      _snack('Ingresa tu celular', _red);
      return;
    }

    setState(() => _cargando = true);

    try {
      var fotoUrl = _fotoPerfilUrl;
      if (_fotoSeleccionada != null) {
        fotoUrl = await _fotos.subir(_fotoSeleccionada!) ?? fotoUrl;
      }
      final updateData = {
        'nombre': nombre,
        'nombres': nombres,
        'apellidos': apellidos,
        'usuario': usuario,
        'usuario_normalizado': usuario,
        'foto_perfil_url': fotoUrl,
        'celular': celular,
        'email': _emailCtrl.text.trim(),
        'direccion': direccion,
        'referencia_entrega': _referenciaCtrl.text.trim(),
        'zona_id': _zonaId,
        'zona_nombre': _zonaNombre,
        'latitud': _latitud,
        'longitud': _longitud,
        'estado': _estado,
        'municipio': _municipio,
        'parroquia': _parroquia,
        'caserio': _caserio,
        'ubicacion_link': _ubicacionCtrl.text.trim(),
        'perfil_actualizado_en': FieldValue.serverTimestamp(),
      };

      final db = FirebaseFirestore.instance;
      await db.runTransaction((tx) async {
        final perfil = db.collection('clientes_app').doc(_cedula);
        final nuevoIndice = db.collection('clientes_usuarios').doc(usuario);
        if (usuario != _usuarioOriginal) {
          final existente = await tx.get(nuevoIndice);
          if (existente.exists) throw StateError('usuario_ocupado');
          tx.set(nuevoIndice, {
            'cedula': _cedula,
            'usuario': usuario,
            'actualizado_en': FieldValue.serverTimestamp(),
          });
          if (_usuarioOriginal.isNotEmpty) {
            tx.delete(db.collection('clientes_usuarios').doc(_usuarioOriginal));
          }
        }
        tx.update(perfil, updateData);
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cliente_nombre', nombre);
      await prefs.setString('cliente_usuario', usuario);
      await prefs.setString('cliente_celular', celular);
      await prefs.setString('cliente_direccion', direccion);
      await prefs.setString('cliente_zona', _zonaId);
      await prefs.setString('cliente_zona_nombre', _zonaNombre);
      await prefs.setString('cliente_ubicacion', _ubicacionCtrl.text.trim());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Perfil actualizado',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
            ),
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

  Future<void> _cambiarContrasena() async {
    final actual = _passActualCtrl.text.trim();
    final nueva = _passNuevaCtrl.text.trim();
    final confirm = _passConfirmCtrl.text.trim();

    if (nueva.length < 6) {
      _snack('La nueva contraseña debe tener mínimo 6 caracteres', _red);
      return;
    }
    if (nueva != confirm) {
      _snack('Las contraseñas no coinciden', _red);
      return;
    }

    // Si el cliente ya tiene contraseña, exigir la actual correcta.
    if (_hashActual.isNotEmpty) {
      if (actual.isEmpty) {
        _snack('Ingresa tu contraseña actual', _red);
        return;
      }
      if (hashPassword(actual) != _hashActual) {
        _snack('La contraseña actual no es correcta', _red);
        return;
      }
    }

    setState(() => _cambiandoPass = true);
    try {
      await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(_cedula)
          .update({'contrasena_hash': hashPassword(nueva)});
      _passActualCtrl.clear();
      _passNuevaCtrl.clear();
      _passConfirmCtrl.clear();
      setState(() => _hashActual = hashPassword(nueva));
      if (mounted) {
        _snack('Contraseña actualizada', _green);
      }
    } catch (e) {
      if (mounted) _snack('Error al cambiar la contraseña', _red);
      debugPrint('Error cambiando contraseña: $e');
    } finally {
      if (mounted) setState(() => _cambiandoPass = false);
    }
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
                      child: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: _ink,
                        size: 18,
                      ),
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
                      onTap: () async {
                        final foto = await _fotos.seleccionar();
                        if (foto != null && mounted) {
                          setState(() => _fotoSeleccionada = foto);
                        }
                      },
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: _green.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: _fotoSeleccionada != null
                              ? _miniaturaFoto(_fotoSeleccionada!, 80)
                              : _fotoPerfilUrl.isNotEmpty
                              ? ClipOval(
                                  child: Image.network(
                                    urlImagenOptimizada(_fotoPerfilUrl),
                                    width: 80,
                                    height: 80,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, error, stack) =>
                                        const Icon(
                                          Icons.person_outline_rounded,
                                          color: _green,
                                          size: 36,
                                        ),
                                  ),
                                )
                              : _nombresCtrl.text.isNotEmpty
                              ? Text(
                                  _nombresCtrl.text[0].toUpperCase(),
                                  style: GoogleFonts.philosopher(
                                    color: _green,
                                    fontSize: 36,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : Icon(
                                  Icons.person_outline_rounded,
                                  color: _green,
                                  size: 36,
                                ),
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final foto = await _fotos.seleccionar();
                        if (foto != null && mounted)
                          setState(() => _fotoSeleccionada = foto);
                      },
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: const Text(
                        'Agregar o cambiar foto de perfil (opcional)',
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
                          const SizedBox(height: 4),
                          Text(
                            'Los campos con * son obligatorios.',
                            style: GoogleFonts.dmSans(
                              color: _inkSoft,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildField(
                            ctrl: _nombresCtrl,
                            label: 'Nombres *',
                            icon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _apellidosCtrl,
                            label: 'Apellidos *',
                            icon: Icons.badge_outlined,
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _usuarioCtrl,
                            label: 'Nombre de usuario *',
                            icon: Icons.alternate_email_rounded,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '4 a 20 caracteres: letras minúsculas, números, punto o guion bajo. Se usa para iniciar sesión.',
                            style: GoogleFonts.dmSans(
                              color: _inkSoft,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _cedulaCtrl,
                            label: 'Cédula de identidad (no editable)',
                            icon: Icons.badge_outlined,
                            readOnly: true,
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _celularCtrl,
                            label: 'Celular / WhatsApp *',
                            icon: Icons.phone_outlined,
                            keyboard: TextInputType.phone,
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _emailCtrl,
                            label: 'Correo electrónico (opcional)',
                            icon: Icons.email_outlined,
                            keyboard: TextInputType.emailAddress,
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
                          const SizedBox(height: 4),
                          Text(
                            'Zona, punto en el mapa, dirección y referencia son obligatorios.',
                            style: GoogleFonts.dmSans(
                              color: _inkSoft,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 16),

                          GestureDetector(
                            onTap: _mostrarSelectorZona,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                color: _bg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    color: _inkSoft,
                                    size: 20,
                                  ),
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
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSoft,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_zonaId.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _green.withValues(alpha: .06),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.account_tree_outlined,
                                    color: _green,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      [
                                            _caserio,
                                            _parroquia,
                                            _municipio,
                                            _estado,
                                          ]
                                          .where((parte) => parte.isNotEmpty)
                                          .join(' · '),
                                      style: GoogleFonts.dmSans(
                                        color: _green,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),

                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _seleccionarEnMapa,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: _bg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _green.withValues(alpha: .25),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.map_outlined, color: _green),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _latitud.isEmpty
                                              ? 'Elegir punto en el mapa'
                                              : 'Cambiar punto de entrega',
                                          style: GoogleFonts.dmSans(
                                            color: _ink,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (_direccionCtrl.text.isNotEmpty)
                                          Text(
                                            _direccionCtrl.text,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.dmSans(
                                              color: _inkSoft,
                                              fontSize: 11,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: _inkSoft,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildField(
                            ctrl: _direccionCtrl,
                            label: 'Dirección encontrada',
                            icon: Icons.location_on_outlined,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 14),
                          _buildField(
                            ctrl: _referenciaCtrl,
                            label: 'Referencia para la entrega',
                            icon: Icons.near_me_outlined,
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Cambiar contraseña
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
                            'Cambiar contraseña',
                            style: GoogleFonts.philosopher(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (_hashActual.isNotEmpty) ...[
                            _buildPasswordField(
                              ctrl: _passActualCtrl,
                              label: 'Contraseña actual',
                              obscure: _ocultarPassActual,
                              onToggle: () => setState(
                                () => _ocultarPassActual = !_ocultarPassActual,
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          _buildPasswordField(
                            ctrl: _passNuevaCtrl,
                            label: 'Nueva contraseña (mín. 6)',
                            obscure: _ocultarPassNueva,
                            onToggle: () => setState(
                              () => _ocultarPassNueva = !_ocultarPassNueva,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildPasswordField(
                            ctrl: _passConfirmCtrl,
                            label: 'Confirmar nueva contraseña',
                            obscure: _ocultarPassConfirm,
                            onToggle: () => setState(
                              () => _ocultarPassConfirm = !_ocultarPassConfirm,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _orange,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _cambiandoPass
                                  ? null
                                  : _cambiarContrasena,
                              child: _cambiandoPass
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      'CAMBIAR CONTRASEÑA',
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
                              child: Text(
                                'CANCELAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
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
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      'GUARDAR',
                                      style: GoogleFonts.dmSans(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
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
          ],
        ),
      ),
    );
  }

  Widget _miniaturaFoto(XFile archivo, double size) => FutureBuilder(
    future: archivo.readAsBytes(),
    builder: (context, snapshot) {
      if (!snapshot.hasData)
        return const SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      return ClipOval(
        child: Image.memory(
          snapshot.data!,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    },
  );

  void _mostrarSelectorZona() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: .65,
        minChildSize: .4,
        maxChildSize: .92,
        expand: false,
        builder: (_, scrollController) => Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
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
              Text(
                'Elige la zona que cubre tu dirección. Verás estado, municipio y parroquia antes de abrir el mapa.',
                style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _zonas.isEmpty
                    ? Center(
                        child: Text(
                          'No hay zonas disponibles',
                          style: GoogleFonts.dmSans(color: _inkSoft),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: _zonas.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final zona = _zonas[index];
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _zonaId = zona['id'];
                                _zonaNombre = zona['nombre'];
                                _estado = zona['estado']?.toString() ?? _estado;
                                _municipio =
                                    zona['municipio']?.toString() ?? _municipio;
                                _parroquia =
                                    zona['parroquia']?.toString() ?? _parroquia;
                                final caserios = List<String>.from(
                                  zona['caserios'] ?? const [],
                                );
                                if (!caserios.contains(_caserio)) _caserio = '';
                              });
                              Navigator.pop(context);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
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
                                    color: _zonaId == zona['id']
                                        ? _green
                                        : _inkSoft,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          zona['nombre'],
                                          style: GoogleFonts.dmSans(
                                            color: _ink,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _descripcionZona(zona),
                                          style: GoogleFonts.dmSans(
                                            color: _inkSoft,
                                            fontSize: 11,
                                          ),
                                        ),
                                        if ((zona['caserios'] as List? ??
                                                const [])
                                            .isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 3,
                                            ),
                                            child: Text(
                                              'Caseríos: ${(zona['caserios'] as List).join(', ')}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.dmSans(
                                                color: _green,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (_zonaId == zona['id'])
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      color: _green,
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController ctrl,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      style: GoogleFonts.dmSans(color: _ink, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.dmSans(color: _inkSoft),
        prefixIcon: Icon(Icons.lock_outline_rounded, color: _inkSoft, size: 20),
        suffixIcon: GestureDetector(
          onTap: onToggle,
          child: Icon(
            obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            color: _inkSoft,
            size: 20,
          ),
        ),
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

  Widget _buildField({
    required TextEditingController ctrl,
    required String label,
    required IconData icon,
    TextInputType? keyboard,
    int maxLines = 1,
    bool readOnly = false,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      maxLines: maxLines,
      readOnly: readOnly,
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
