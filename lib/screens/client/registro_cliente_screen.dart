import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../helpers/cliente_validation.dart';
import '../../helpers/password_helper.dart';
import '../../services/foto_perfil_service.dart';
import '../../services/session_service.dart';
import 'login_cliente_screen.dart';
import 'terminos_screen.dart';
import 'selector_ubicacion_cliente.dart';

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
  final _usuarioCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _passConfirmCtrl = TextEditingController();

  // Paso 2
  final _nombresCtrl = TextEditingController();
  final _apellidosCtrl = TextEditingController();
  final _celularCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _direccionCtrl = TextEditingController();
  final _referenciaCtrl = TextEditingController();
  String _zonaId = '';
  String _zonaNombre = '';
  String _detalleZonaSugerida = '';
  bool _zonaSugerida = false;
  String _latitud = '';
  String _longitud = '';
  String _estadoSeleccionado = '';
  String _municipioSeleccionado = '';
  String _parroquiaSeleccionada = '';
  String _caserioSeleccionado = '';
  List<Map<String, dynamic>> _zonas = [];
  bool _cargandoZonas = true;
  String? _errorZonas;
  final _fotos = FotoPerfilService();
  XFile? _fotoSeleccionada;
  bool _subiendoFoto = false;

  @override
  void initState() {
    super.initState();
    _cargarZonas();
  }

  @override
  void dispose() {
    _cedulaCtrl.dispose();
    _usuarioCtrl.dispose();
    _passCtrl.dispose();
    _passConfirmCtrl.dispose();
    _nombresCtrl.dispose();
    _apellidosCtrl.dispose();
    _celularCtrl.dispose();
    _emailCtrl.dispose();
    _direccionCtrl.dispose();
    _referenciaCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarZonas() async {
    if (mounted) {
      setState(() {
        _cargandoZonas = true;
        _errorZonas = null;
      });
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('delivery_zonas')
          .get()
          .timeout(const Duration(seconds: 15));
      final zonas =
          snap.docs
              .where((d) => d.data()['activo'] != false)
              .map((d) {
                final data = d.data();
                return <String, dynamic>{
                  'id': d.id,
                  'nombre': (data['nombre'] ?? '').toString().trim(),
                  'estado': (data['estado'] ?? 'Lara').toString(),
                  'municipio': (data['municipio'] ?? 'Andrés Eloy Blanco')
                      .toString(),
                  'parroquia': (data['parroquia'] ?? 'Sanare').toString(),
                  'caserios': data['caserios'] is List
                      ? List<String>.from(
                          data['caserios'].map((e) => e.toString()),
                        )
                      : <String>[],
                };
              })
              .where((zona) => (zona['nombre'] as String).isNotEmpty)
              .toList()
            ..sort(
              (a, b) =>
                  (a['nombre'] as String).compareTo(b['nombre'] as String),
            );
      if (mounted) {
        setState(() {
          _zonas = zonas;
          _cargandoZonas = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando zonas: $e');
      if (mounted) {
        setState(() {
          _cargandoZonas = false;
          _errorZonas = e is FirebaseException && e.code == 'permission-denied'
              ? 'No tenemos permiso para consultar las zonas. El equipo debe verificar el acceso de lectura.'
              : 'No pudimos cargar las zonas. Revisa tu conexión e inténtalo de nuevo.';
        });
      }
    }
  }

  // ===========================================================================
  // PASO 1: Validar cuenta
  // ===========================================================================
  Future<void> _continuarAlPaso2() async {
    final cedula = _cedulaCtrl.text.trim();
    final usuario = ClienteValidation.normalizarUsuario(_usuarioCtrl.text);
    final pass = _passCtrl.text.trim();
    final passConfirm = _passConfirmCtrl.text.trim();

    final errorCedula = ClienteValidation.cedula(cedula);
    if (errorCedula != null) {
      _snack(errorCedula, _red);
      return;
    }
    final errorUsuario = ClienteValidation.usuario(usuario);
    if (errorUsuario != null) {
      _snack('Nombre de usuario: $errorUsuario', _red);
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

    setState(() => _cargando = true);
    try {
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
    final nombres = _nombresCtrl.text.trim();
    final apellidos = _apellidosCtrl.text.trim();
    final nombre = '$nombres $apellidos'.trim();
    final usuario = ClienteValidation.normalizarUsuario(_usuarioCtrl.text);
    final celular = _celularCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final direccion = _direccionCtrl.text.trim();
    final referencia = _referenciaCtrl.text.trim();
    final cedula = _cedulaCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    final errorNombre = ClienteValidation.nombresApellidos(nombres, apellidos);
    if (errorNombre != null) {
      _snack(errorNombre, _red);
      return;
    }
    if (celular.isEmpty) {
      _snack('Ingresa tu celular o WhatsApp', _red);
      return;
    }
    if (email.isNotEmpty &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      _snack('Ingresa un correo electrónico válido', _red);
      return;
    }
    if (_zonaId.isEmpty && (!_zonaSugerida || _zonaNombre.trim().isEmpty)) {
      _snack(
        'Selecciona una zona o sugiere la tuya para completar el registro.',
        _red,
      );
      return;
    }
    if (direccion.isEmpty) {
      _snack('Ingresa tu dirección de entrega', _red);
      return;
    }
    if (referencia.isEmpty) {
      _snack('Agrega una referencia para facilitar la entrega', _red);
      return;
    }
    if (!_aceptaTerminos) {
      _snack('Debes aceptar los términos y condiciones', _red);
      return;
    }

    setState(() => _cargando = true);

    try {
      final hash = hashPassword(pass);
      String fotoUrl = '';
      if (_fotoSeleccionada != null) {
        setState(() => _subiendoFoto = true);
        fotoUrl = await _fotos.subir(_fotoSeleccionada!) ?? '';
        if (mounted) setState(() => _subiendoFoto = false);
      }

      final userData = {
        'uid': '',
        'cedula': cedula,
        'nombre': nombre,
        'nombres': nombres,
        'apellidos': apellidos,
        'usuario': usuario,
        'usuario_normalizado': usuario,
        'foto_perfil_url': fotoUrl,
        'celular': celular,
        'direccion': direccion,
        'zona_id': _zonaId,
        'zona_nombre': _zonaNombre,
        if (_zonaSugerida) 'zona_sugerida': _zonaNombre,
        if (_zonaSugerida) 'zona_detalle_sugerido': _detalleZonaSugerida,
        'estado': _estadoSeleccionado,
        'municipio': _municipioSeleccionado,
        'parroquia': _parroquiaSeleccionada,
        'caserio': _caserioSeleccionado,
        'email': email,
        'referencia_entrega': referencia,
        'contrasena_hash': hash,
        'fcm_token': '',
        'ubicacion_link': _latitud.isEmpty
            ? ''
            : 'https://www.google.com/maps/search/?api=1&query=$_latitud,$_longitud',
        'latitud': _latitud,
        'longitud': _longitud,
        'terminos_aceptados': true,
        'fecha_aceptacion_terminos': Timestamp.now(),
        'perfil_actualizado_en': Timestamp.now(),
      };

      final registrar = FirebaseFunctions.instance.httpsCallable(
        'registrarCliente',
      );
      final resultado = await registrar.call({'perfil': userData});
      final token = resultado.data['token'] as String;
      await FirebaseAuth.instance.signInWithCustomToken(token);

      final perfilAutenticado = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .get();
      final perfilGuardado = perfilAutenticado.data() ?? userData;

      // Crear y notificar la sesión mediante la fuente de verdad de la app.
      // Escribir solo en SharedPreferences dejaba la UI con el estado anterior
      // hasta que se reiniciaba la aplicación.
      await SessionService().loginCliente(cedula: cedula, data: perfilGuardado);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '¡Cuenta creada! Bienvenido a Mi Bojo.',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
            ),
            backgroundColor: _green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _cargando = false);
      _subiendoFoto = false;
      _snack(
        e.toString().contains('nombre de usuario ya está en uso')
            ? 'Ese nombre de usuario ya está en uso'
            : e.toString().contains('cédula ya está registrada')
            ? 'Esta cédula ya está registrada'
            : 'Error al crear la cuenta. Intenta de nuevo.',
        _red,
      );
      debugPrint('Registro error: $e');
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

  Future<void> _leerYaceptarTerminos() async {
    final acepto = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const TerminosScreen(mostrarAccionAceptar: true),
      ),
    );
    if (acepto == true && mounted) {
      setState(() => _aceptaTerminos = true);
    }
  }

  String _contextoDeZona() {
    for (final zona in _zonas) {
      if (zona['id'] == _zonaId) {
        final caserios = List<String>.from(zona['caserios'] ?? const []);
        return [
          if ((zona['parroquia'] ?? '').toString().isNotEmpty)
            zona['parroquia'],
          if ((zona['municipio'] ?? '').toString().isNotEmpty)
            zona['municipio'],
          if ((zona['estado'] ?? '').toString().isNotEmpty) zona['estado'],
          ...caserios.take(4),
          'Venezuela',
        ].join(', ');
      }
    }
    return 'Sanare, Andrés Eloy Blanco, Lara, Venezuela';
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final escritorio = ancho >= 900;
    final formulario = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!escritorio)
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton.filledTonal(
              tooltip: 'Volver',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        if (!escritorio) const SizedBox(height: 16),
        _encabezadoPaso(),
        const SizedBox(height: 24),
        _barraProgreso(),
        const SizedBox(height: 24),
        Container(
          padding: EdgeInsets.all(escritorio ? 32 : 22),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE5EDE7)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF173B24).withValues(alpha: 0.07),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: _pasoActual == 1 ? _buildPaso1() : _buildPaso2(),
        ),
        const SizedBox(height: 20),
        Center(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 5,
            children: [
              Text(
                '¿Ya tienes cuenta?',
                style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 13),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginClienteScreen()),
                ),
                child: Text(
                  'Iniciar sesión',
                  style: GoogleFonts.dmSans(
                    color: _green,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: escritorio ? 40 : 18,
            vertical: escritorio ? 32 : 16,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: escritorio
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _panelBienvenida()),
                        const SizedBox(width: 48),
                        SizedBox(width: 510, child: formulario),
                      ],
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: formulario,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _encabezadoPaso() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        _pasoActual == 1 ? 'Crea tu cuenta' : 'Completa tu perfil',
        style: GoogleFonts.philosopher(
          color: _ink,
          fontSize: 30,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        _pasoActual == 1
            ? 'Tus datos seguros para comprar en Mi Bojó.'
            : 'Así podremos llevar tu pedido al lugar correcto.',
        style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 14),
      ),
    ],
  );

  Widget _barraProgreso() => Row(
    children: [
      _stepDot(1),
      const SizedBox(width: 8),
      _stepDot(2),
      const SizedBox(width: 12),
      Text(
        'PASO $_pasoActual DE 2',
        style: GoogleFonts.dmSans(
          color: _inkSoft,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );

  Widget _panelBienvenida() => Padding(
    padding: const EdgeInsets.only(top: 40, right: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton.filledTonal(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const SizedBox(height: 56),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: _green.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.eco_rounded, color: _green, size: 34),
        ),
        const SizedBox(height: 24),
        Text(
          'Del campo a tu mesa.',
          style: GoogleFonts.philosopher(
            color: _ink,
            fontWeight: FontWeight.bold,
            fontSize: 42,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Regístrate una sola vez y disfruta un mercado más sencillo, con entregas coordinadas según tu comunidad.',
          style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 16, height: 1.6),
        ),
        const SizedBox(height: 30),
        _beneficio(Icons.local_shipping_outlined, 'Entrega en tu zona'),
        const SizedBox(height: 16),
        _beneficio(
          Icons.shopping_basket_outlined,
          'Productos de productores locales',
        ),
        const SizedBox(height: 16),
        _beneficio(Icons.verified_user_outlined, 'Tu información protegida'),
      ],
    ),
  );

  Widget _beneficio(IconData icon, String texto) => Row(
    children: [
      Icon(icon, color: _green, size: 21),
      const SizedBox(width: 12),
      Text(
        texto,
        style: GoogleFonts.dmSans(
          color: _ink,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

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
          label: 'Cédula de identidad *',
          icon: Icons.badge_outlined,
          keyboard: TextInputType.number,
        ),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _usuarioCtrl,
          label: 'Nombre de usuario *',
          icon: Icons.alternate_email_rounded,
        ),
        const SizedBox(height: 6),
        _ayudaCampo(
          'Obligatorio · 4 a 20 caracteres: letras minúsculas, números, punto o guion bajo. Lo usarás para iniciar sesión.',
        ),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _passCtrl,
          label: 'Contraseña * (mín. 6)',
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
          label: 'Confirmar contraseña *',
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
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    'CONTINUAR',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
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
        _tituloSeccion(
          'Datos de contacto',
          'Los campos con * son obligatorios.',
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
        _selectorFotoPerfil(),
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
        const SizedBox(height: 14),

        _tituloSeccion(
          'Tu zona de entrega',
          'Selecciona una zona disponible o sugiere la tuya para crear tu cuenta.',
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
                    _zonaNombre.isNotEmpty
                        ? '${_zonaSugerida ? 'Sugerida: ' : ''}$_zonaNombre'
                        : _cargandoZonas
                        ? 'Cargando zonas de entrega…'
                        : _errorZonas ?? 'Selecciona tu zona de entrega',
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
        if (_zonaSugerida) ...[
          const SizedBox(height: 8),
          _ayudaCampo(
            'La zona quedará pendiente de revisión. Podrás usar delivery cuando el equipo la habilite.',
          ),
        ],
        const SizedBox(height: 14),

        _tituloSeccion(
          'Dirección y referencia',
          'Marca tu punto en el mapa o escribe la dirección manualmente.',
        ),
        const SizedBox(height: 14),
        _selectorMapa(),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _direccionCtrl,
          label: 'Dirección de entrega *',
          icon: Icons.home_outlined,
        ),
        _ayudaCampo(
          'Puedes escribir tu dirección aunque no marques un punto en el mapa. Para solicitar delivery necesitarás compartir la ubicación exacta al hacer el pedido.',
        ),
        const SizedBox(height: 14),
        _buildField(
          ctrl: _referenciaCtrl,
          label: 'Punto de referencia para la entrega *',
          icon: Icons.near_me_outlined,
        ),

        const SizedBox(height: 18),

        // Términos: se aceptan solo después de abrir y leer el documento.
        GestureDetector(
          onTap: _leerYaceptarTerminos,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _aceptaTerminos ? _green.withValues(alpha: 0.08) : _bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _aceptaTerminos
                    ? _green
                    : _inkSoft.withValues(alpha: 0.35),
              ),
            ),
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
                  child: Text(
                    _aceptaTerminos
                        ? 'Términos y condiciones aceptados'
                        : 'Lee y acepta los términos y condiciones para continuar',
                    style: GoogleFonts.dmSans(
                      color: _aceptaTerminos ? _green : _inkSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  Icons.description_outlined,
                  color: _aceptaTerminos ? _green : _inkSoft,
                  size: 20,
                ),
              ],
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
            onPressed: _cargando ? null : _crearCuenta,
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
                    'CREAR MI CUENTA',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _selectorFotoPerfil() => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: _subiendoFoto
        ? null
        : () async {
            final foto = await _fotos.seleccionar();
            if (foto != null && mounted) {
              setState(() => _fotoSeleccionada = foto);
            }
          },
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: _green.withValues(alpha: .12),
            child: _fotoSeleccionada == null
                ? const Icon(Icons.add_a_photo_outlined, color: _green)
                : _miniaturaFoto(_fotoSeleccionada!),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Foto de perfil (opcional)',
                  style: GoogleFonts.dmSans(
                    color: _ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Puedes agregarla ahora o más tarde desde tu perfil.',
                  style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 11),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: _inkSoft),
        ],
      ),
    ),
  );

  Widget _miniaturaFoto(XFile archivo) => FutureBuilder(
    future: archivo.readAsBytes(),
    builder: (context, snapshot) {
      if (!snapshot.hasData)
        return const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      return ClipOval(
        child: Image.memory(
          snapshot.data!,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
        ),
      );
    },
  );

  Widget _selectorMapa() => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () async {
      final resultado = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => SelectorUbicacionCliente(
            contextoZona: _contextoDeZona(),
            latitud: double.tryParse(_latitud),
            longitud: double.tryParse(_longitud),
          ),
        ),
      );
      if (resultado == null || !mounted) return;
      setState(() {
        _latitud = resultado['latitud']?.toString() ?? '';
        _longitud = resultado['longitud']?.toString() ?? '';
        _direccionCtrl.text = resultado['direccion']?.toString() ?? '';
        _estadoSeleccionado = resultado['estado']?.toString() ?? '';
        _municipioSeleccionado = resultado['municipio']?.toString() ?? '';
        _parroquiaSeleccionada = resultado['parroquia']?.toString() ?? '';
        _caserioSeleccionado = resultado['caserio']?.toString() ?? '';
      });
    },
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE6DE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.map_outlined, color: _green),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _latitud.isEmpty
                          ? 'Selecciona tu punto en el mapa'
                          : 'Ubicación seleccionada',
                      style: GoogleFonts.dmSans(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Usa el GPS o mueve el pin a tu casa',
                      style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: _inkSoft),
            ],
          ),
          if (_direccionCtrl.text.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Text(
              _direccionCtrl.text,
              style: GoogleFonts.dmSans(
                color: _ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                _estadoSeleccionado,
                _municipioSeleccionado,
                _parroquiaSeleccionada,
                _caserioSeleccionado,
              ].where((parte) => parte.isNotEmpty).join(' · '),
              style: GoogleFonts.dmSans(color: _green, fontSize: 11),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _tituloSeccion(String titulo, String detalle) => Align(
    alignment: Alignment.centerLeft,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: GoogleFonts.dmSans(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(detalle, style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 12)),
      ],
    ),
  );

  Widget _ayudaCampo(String texto) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Text(
        texto,
        style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 11),
      ),
    ),
  );

  void _mostrarSelectorZona() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, scrollController) => Container(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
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
              const SizedBox(height: 6),
              Text(
                'Desliza para ver todas las zonas disponibles.',
                style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _cargandoZonas
                    ? const Center(child: CircularProgressIndicator())
                    : _errorZonas != null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _errorZonas!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.dmSans(color: _inkSoft),
                            ),
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: _cargarZonas,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Volver a intentar'),
                            ),
                          ],
                        ),
                      )
                    : _zonas.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Aún no hay zonas habilitadas. Puedes sugerir la tuya y terminar el registro.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.dmSans(color: _inkSoft),
                            ),
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: _cargarZonas,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Actualizar zonas'),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: _zonas.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final zona = _zonas[index];
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _zonaId = zona['id'];
                                _zonaNombre = zona['nombre'];
                                _zonaSugerida = false;
                                _detalleZonaSugerida = '';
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
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${zona['estado']} · ${zona['municipio']} · ${zona['parroquia']}',
                                          style: GoogleFonts.dmSans(
                                            color: _inkSoft,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _sugerirZona();
                },
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('MI ZONA NO APARECE · SUGERIRLA'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sugerirZona() async {
    final zonaCtrl = TextEditingController();
    final detalleCtrl = TextEditingController();
    final enviar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sugiere tu zona de delivery'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: zonaCtrl,
              decoration: const InputDecoration(
                labelText: 'Caserío, sector o zona',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: detalleCtrl,
              decoration: const InputDecoration(
                labelText: 'Municipio, parroquia o referencia',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCELAR'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ENVIAR'),
          ),
        ],
      ),
    );
    final zonaSugerida = zonaCtrl.text.trim();
    final detalle = detalleCtrl.text.trim();
    zonaCtrl.dispose();
    detalleCtrl.dispose();
    if (enviar != true || zonaSugerida.isEmpty || !mounted) return;
    setState(() {
      _zonaId = '';
      _zonaNombre = zonaSugerida;
      _zonaSugerida = true;
      _detalleZonaSugerida = detalle;
    });
    _snack(
      'Zona anotada. Puedes terminar el registro; el equipo revisará si puede habilitar el delivery.',
      _green,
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
