import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../helpers/imagen_helper.dart';
import '../../helpers/platform_detector.dart';
import '../../helpers/whatsapp_helper.dart';

import '../../models/producto.dart';
import '../../services/session_service.dart';
import '../client/perfil_cliente_screen.dart';
import '../client/editar_perfil_cliente_screen.dart';
import '../client/login_cliente_screen.dart';
import '../client/mis_pedidos_screen.dart';
import '../client/catalogo_screen.dart';
import 'scanner_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  String _versionActual = '';
  bool _descargandoActualizacion = false;
  double _progresoDescarga = 0.0;
  String _nombreCliente = '';
  bool _esModoOscuro = false;
  Color _colorPrimario = const Color(0xFF2E7D32);
  Color _colorSecundario = const Color(0xFFEF6C00);
  Map<String, dynamic> _configData = {};
  bool _configCargada = false;
  int _currentNavIndex = 0;

  Map<String, dynamic>? _webBannerData;
  bool _webBannerVisible = true;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _otaSub;
  bool _modalOTAAbierto = false;
  bool _modalPerfilAbierto = false;
  Map<String, dynamic>? _configActualizacionPerfil;
  List<Map<String, dynamic>> _productosDestacados = [];
  List<Map<String, dynamic>> _productosVerduleria = [];
  String _sedeActual = 'sanare';

  @override
  void initState() {
    super.initState();
    // Escuchar cambios de sesión (logout, login)
    SessionService().addListener(_onSessionChanged);
    _inicializarPantalla();
    // Si el admin activa una actualización con la app abierta, reaccionar.
    _otaSub = FirebaseFirestore.instance
        .collection('configuracion_app')
        .doc('banner_emergente')
        .snapshots()
        .listen((doc) {
          if (!mounted) return;
          if (!doc.exists || doc.data() == null) return;
          final data = doc.data()!;
          // Migración para clientes ya registrados: configuraciones creadas
          // antes de este módulo no tienen el campo y deben solicitar datos.
          // Al guardar desde Admin se respeta explícitamente true/false.
          final perfilActualizacionActiva =
              data.containsKey('perfil_actualizacion_activa')
              ? data['perfil_actualizacion_activa'] == true
              : true;
          if (perfilActualizacionActiva) {
            _configActualizacionPerfil = data;
            unawaited(_revisarActualizacionPerfil(data));
          } else {
            _configActualizacionPerfil = null;
          }
          if (kIsWeb) return;
          if (data['activo'] != true) return;
          final String versionExigida = (data['version_requerida'] ?? '')
              .toString()
              .trim();
          final bool esAct = data['es_actualizacion'] == true;
          if (!esAct) return;
          if (versionExigida.isEmpty) return;
          if (_evaluarMatematicaVersiones(_versionActual, versionExigida)) {
            // Evitar spam del modal si ya está abierto.
            if (_modalOTAAbierto) return;
            _modalOTAAbierto = true;
            unawaited(
              _lanzarModalOTA(data, desactualizado: true).whenComplete(() {
                _modalOTAAbierto = false;
              }),
            );
          }
        });
  }

  Future<void> _revisarActualizacionPerfil(Map<String, dynamic> config) async {
    final sesion = SessionService();
    if (!mounted || !sesion.esCliente || _modalPerfilAbierto) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(sesion.clienteCedula)
          .get()
          .timeout(const Duration(seconds: 8));
      final data = doc.data();
      if (!mounted || data == null) return;
      final campos = List<String>.from(
        config['perfil_campos_obligatorios'] ??
            const <String>[
              'nombre',
              'usuario',
              'celular',
              'zona_id',
              'direccion',
              'referencia_entrega',
              'latitud',
            ],
      );
      final faltantes = campos
          .where((campo) => data[campo]?.toString().trim().isEmpty ?? true)
          .toList();
      if (faltantes.isEmpty) return;
      _modalPerfilAbierto = true;
      final obligatorio = config['perfil_actualizacion_obligatoria'] == true;
      await showDialog<void>(
        context: context,
        barrierDismissible: !obligatorio,
        builder: (dialogContext) => Dialog(
          insetPadding: const EdgeInsets.all(22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                colors: [Color(0xFFF8FCF8), Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2E7D32).withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: const Icon(
                        Icons.manage_accounts_rounded,
                        color: Color(0xFF2E7D32),
                        size: 29,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tu perfil necesita atención',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF12301D),
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Solo tomará un momento',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  '${config['perfil_actualizacion_mensaje'] ?? 'Actualiza tus datos para seguir disfrutando de Mi Bojó.'}',
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFF26352B),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D32).withValues(alpha: .07),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Información por completar',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1C5930),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final campo in faltantes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 5),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_outline_rounded,
                                color: Color(0xFF2E7D32),
                                size: 17,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _nombreCampoPerfil(campo),
                                style: const TextStyle(
                                  color: Color(0xFF26352B),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(dialogContext);
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const EditarPerfilClienteScreen(),
                        ),
                      );
                      if (mounted)
                        unawaited(_revisarActualizacionPerfil(config));
                    },
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Actualizar mis datos'),
                  ),
                ),
                if (!obligatorio)
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Lo haré más tarde'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      // Si no hay conexión no bloqueamos el uso del catálogo.
    } finally {
      _modalPerfilAbierto = false;
    }
  }

  String _nombreCampoPerfil(String campo) => switch (campo) {
    'nombre' => 'nombre completo',
    'usuario' => 'usuario',
    'celular' => 'celular',
    'zona_id' => 'zona de entrega',
    'direccion' => 'dirección',
    'referencia_entrega' => 'referencia',
    'latitud' => 'punto en el mapa',
    _ => campo,
  };

  @override
  void dispose() {
    _otaSub?.cancel();
    SessionService().removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    final session = SessionService();
    final nuevoNombre = session.nombreParaMostrar;
    if (_nombreCliente != nuevoNombre) {
      setState(() {
        _nombreCliente = nuevoNombre;
        if (_currentNavIndex == 3 && !session.esCliente) {
          _currentNavIndex = 0;
        }
      });
    }
    final configPerfil = _configActualizacionPerfil;
    if (configPerfil != null)
      unawaited(_revisarActualizacionPerfil(configPerfil));
  }

  Future<void> _inicializarPantalla() async {
    await _obtenerVersionLocal();
    await _obtenerDatosLocales();
    await _cargarConfigFirestore();
    _cargarProductosDestacados();
    _cargarProductosVerduleria();
    if (kIsWeb) _cargarBannerWeb();
    if (mounted) {
      _revisarEstatusActualizacionOTA().timeout(
        const Duration(seconds: 5),
        onTimeout: () => debugPrint(
          'Servidor de actualizaciones OTA no disponible; se continúa sin conexión.',
        ),
      );
    }
  }

  Future<void> _cargarProductosDestacados() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _sedeActual = prefs.getString('sede_preferida') ?? 'sanare';
      double limiteGlobal = prefs.getDouble('limite_stock_global') ?? 5;

      try {
        final configSnap = await FirebaseFirestore.instance
            .collection('configuracion')
            .doc('sistema')
            .get();
        if (configSnap.exists && configSnap.data() != null) {
          final data = configSnap.data()!;
          if (data.containsKey('limite_stock_global')) {
            limiteGlobal = ((data['limite_stock_global'] ?? 5) as num)
                .toDouble();
            await prefs.setDouble('limite_stock_global', limiteGlobal);
          }
        }
      } catch (_) {}

      final snap = await FirebaseFirestore.instance
          .collection('productos')
          .limit(40)
          .get();

      if (!mounted) return;

      final productos = snap.docs
          .where((doc) {
            final d = doc.data();
            final disp = calcularDisponibilidad(
              data: d,
              sede: _sedeActual,
              limiteGlobal: limiteGlobal,
            );
            return disp.existeRealmente;
          })
          .take(8)
          .map((doc) {
            final d = doc.data();
            final disp = calcularDisponibilidad(
              data: d,
              sede: _sedeActual,
              limiteGlobal: limiteGlobal,
            );
            return {
              'id': doc.id,
              'nombre': d['nombre'] ?? '',
              'precio': ((d['precio'] ?? 0) as num).toDouble(),
              'imageUrl': d['imageUrl'] ?? '',
              'unidad': d['unidad'] ?? '',
              'categoria': d['categoria'] ?? 'OTROS',
              'seVendePorPeso': d['seVendePorPeso'] ?? false,
              'stock': disp.stockVisible,
            };
          })
          .toList();

      setState(() => _productosDestacados = productos);
    } catch (e) {
      debugPrint('Error cargando productos destacados: $e');
    }
  }

  Future<void> _cargarProductosVerduleria() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _sedeActual = prefs.getString('sede_preferida') ?? 'sanare';
      double limiteGlobal = prefs.getDouble('limite_stock_global') ?? 5;

      try {
        final configSnap = await FirebaseFirestore.instance
            .collection('configuracion')
            .doc('sistema')
            .get();
        if (configSnap.exists && configSnap.data() != null) {
          final data = configSnap.data()!;
          if (data.containsKey('limite_stock_global')) {
            limiteGlobal = ((data['limite_stock_global'] ?? 5) as num)
                .toDouble();
            await prefs.setDouble('limite_stock_global', limiteGlobal);
          }
        }
      } catch (_) {}

      final snap = await FirebaseFirestore.instance
          .collection('productos')
          .get();

      if (!mounted) return;

      final categoriasBuscadas = {'VERDURAS', 'FRUTERIA'};
      final productos = <Map<String, dynamic>>[];

      for (final doc in snap.docs) {
        final d = doc.data();
        final disp = calcularDisponibilidad(
          data: d,
          sede: _sedeActual,
          limiteGlobal: limiteGlobal,
        );
        if (!disp.existeRealmente) continue;
        final cat = (d['categoria'] ?? '').toString().trim().toUpperCase();
        if (!categoriasBuscadas.contains(cat)) continue;

        productos.add({
          'id': doc.id,
          'nombre': d['nombre'] ?? '',
          'precio': ((d['precio'] ?? 0) as num).toDouble(),
          'unidad': d['unidad'] ?? '',
          'categoria': cat,
          'seVendePorPeso': d['seVendePorPeso'] ?? false,
          'stock': disp.stockVisible,
        });
      }

      productos.sort((a, b) {
        final catA = a['categoria'] as String;
        final catB = b['categoria'] as String;
        final cmp = catA.compareTo(catB);
        if (cmp != 0) return cmp;
        return (a['nombre'] as String).compareTo(b['nombre'] as String);
      });

      if (mounted) setState(() => _productosVerduleria = productos);
    } catch (e) {
      debugPrint('Error cargando productos verdulería: $e');
    }
  }

  Future<void> _cargarConfigFirestore() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('principal')
          .get();
      if (doc.exists && doc.data() != null && mounted) {
        final data = doc.data() as Map<String, dynamic>;
        setState(() {
          _configData = data;
          _configCargada = true;
          if (data.containsKey('tema')) {
            var temaData = data['tema'];
            _esModoOscuro = temaData['modo_oscuro'] ?? false;
            _colorPrimario = Color(temaData['color_primario'] ?? 0xFF2E7D32);
            _colorSecundario = Color(
              temaData['color_secundario'] ?? 0xFFEF6C00,
            );
          }
        });
      }
    } catch (e) {
      debugPrint('Error cargando config: $e');
      if (mounted) setState(() => _configCargada = true);
    }
  }

  Future<void> _obtenerVersionLocal() async {
    try {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      setState(() => _versionActual = packageInfo.version);
    } catch (_) {
      setState(() => _versionActual = '1.0.0');
    }
  }

  Future<void> _obtenerDatosLocales() async {
    final session = SessionService();
    setState(() {
      _nombreCliente = session.nombreParaMostrar;
    });
  }

  String get _nombreParaMostrar {
    if (_nombreCliente.isEmpty) return '';
    final partes = _nombreCliente.split(' ');
    return partes.first;
  }

  // ===========================================================================
  // Navegación
  // ===========================================================================

  void _navigateTo(int index) {
    if (index == _currentNavIndex) return;
    if (index == 2 && _nombreCliente.isEmpty) {
      _abrirLogin();
      return;
    }

    setState(() => _currentNavIndex = index);
  }

  void _abrirLogin() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginClienteScreen()),
    );
    if (result == true) _inicializarPantalla();
  }

  void _abrirTienda() {
    setState(() => _currentNavIndex = 1);
  }

  void _abrirEscaner() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
  }

  void _abrirPedidos() {
    if (_nombreCliente.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Inicia sesión para ver tus pedidos.',
            style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
          ),
          backgroundColor: _colorSecundario,
        ),
      );
      _abrirLogin();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MisPedidosScreen()),
    );
  }

  // ===========================================================================
  // SEGURIDAD DE ACCESO ASOCIADOS
  // ===========================================================================

  Future<void> _verificarContrasenaMaestra() async {
    final Color card = _esModoOscuro ? const Color(0xFF1E293B) : Colors.white;
    final Color textoP = _esModoOscuro ? Colors.white : const Color(0xFF0F172A);
    final Color mutedColor = _esModoOscuro ? Colors.white54 : Colors.grey;

    final controller = TextEditingController();
    bool completado = false;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('principal')
          .get();

      String contrasenaGuardada = '';
      if (doc.exists && doc.data() != null) {
        contrasenaGuardada =
            (doc.data()
                as Map<String, dynamic>)['contraseña_maestra_asociados'] ??
            '';
      }

      if (contrasenaGuardada.isEmpty) {
        if (!completado) {
          completado = true;
          Navigator.pushNamed(context, '/login_asociado');
        }
        return;
      }

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          backgroundColor: card,
          child: Container(
            padding: const EdgeInsets.all(28),
            width: 340,
            child: StatefulBuilder(
              builder: (context, setDialogState) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _colorPrimario.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: _colorPrimario,
                      size: 26,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Acceso Restringido',
                    style: GoogleFonts.philosopher(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: textoP,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ingresa la contraseña maestra\nde asociados para continuar',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(
                      color: mutedColor,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: controller,
                    obscureText: true,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(
                      fontSize: 16,
                      color: textoP,
                      letterSpacing: 6,
                    ),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      hintStyle: GoogleFonts.dmSans(
                        color: Colors.grey.shade400,
                        letterSpacing: 4,
                      ),
                      filled: true,
                      fillColor: _esModoOscuro
                          ? Colors.white.withValues(alpha: 0.05)
                          : Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: _colorPrimario,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _validarContrasenaMaestra(
                      controller,
                      contrasenaGuardada,
                      completado,
                      () {
                        completado = true;
                        Navigator.pop(ctx);
                        Navigator.pushNamed(context, '/login_asociado');
                      },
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
                              color: _esModoOscuro
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'CANCELAR',
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                color: mutedColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _validarContrasenaMaestra(
                            controller,
                            contrasenaGuardada,
                            completado,
                            () {
                              completado = true;
                              Navigator.pop(ctx);
                              Navigator.pushNamed(context, '/login_asociado');
                            },
                          ),
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: _colorPrimario,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'INGRESAR',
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
    } catch (e) {
      debugPrint('Error leyendo contraseña maestra: $e');
      if (!completado) {
        completado = true;
        Navigator.pushNamed(context, '/login_asociado');
      }
    }
  }

  void _validarContrasenaMaestra(
    TextEditingController controller,
    String contrasenaGuardada,
    bool completado,
    VoidCallback onExito,
  ) {
    if (controller.text.trim() == contrasenaGuardada) {
      onExito();
    } else {
      controller.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Contraseña incorrecta', style: GoogleFonts.dmSans()),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  // ===========================================================================
  // SISTEMA OTA
  // ===========================================================================

  Future<void> _cargarBannerWeb() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('banner_emergente')
          .get()
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final bool activo = data['activo'] == true;
        // En web siempre mostramos descarga (aunque sea banner de actualización OTA).
        if (activo) {
          final prefs = await SharedPreferences.getInstance();
          // Migración: el flag permanente viejo ya no aplica.
          await prefs.remove('web_banner_dismissed');

          final int ahora = DateTime.now().millisecondsSinceEpoch;
          final int? vistoAt = prefs.getInt('web_banner_dismissed_at');
          final String bannerId =
              (data['ultima_modificacion'] ?? data['apk_url'] ?? '').toString();
          final String vistoId =
              prefs.getString('web_banner_dismissed_id') ?? '';

          // Reaparece si: nunca se cerró, pasó >24h, o el banner/actualización cambió.
          final bool cerradoReciente =
              vistoAt != null &&
              (ahora - vistoAt) < const Duration(hours: 24).inMilliseconds &&
              vistoId == bannerId;

          // Siempre guardamos data para el botón fijo Descargar.
          setState(() {
            _webBannerData = data;
            _webBannerVisible = !cerradoReciente;
          });
        }
      }
    } catch (e) {
      debugPrint('Error cargando banner web: $e');
    }
  }

  void _dismissWebBanner() async {
    setState(() => _webBannerVisible = false);
    final prefs = await SharedPreferences.getInstance();
    final String bannerId =
        (_webBannerData?['ultima_modificacion'] ??
                _webBannerData?['apk_url'] ??
                '')
            .toString();
    await prefs.setInt(
      'web_banner_dismissed_at',
      DateTime.now().millisecondsSinceEpoch,
    );
    await prefs.setString('web_banner_dismissed_id', bannerId);
    await prefs.remove('web_banner_dismissed');
  }

  bool _esIOSWeb() {
    if (!kIsWeb) return false;
    return esIOSWeb();
  }

  /// Descarga web: en iOS avisa que el archivo es APK (Android); en Android descarga directo.
  Future<void> _descargarAppWeb({String? apkForzado}) async {
    final String apk = (apkForzado ?? _webBannerData?['apk_url'] ?? '')
        .toString();
    if (apk.isEmpty) return;

    if (_esIOSWeb()) {
      await _mostrarDialogoConfirmacionApkIOS(apk);
      return;
    }

    await launchUrl(Uri.parse(apk), mode: LaunchMode.externalApplication);
  }

  Future<void> _mostrarDialogoConfirmacionApkIOS(String apk) async {
    final Color card = _esModoOscuro ? const Color(0xFF1E293B) : Colors.white;
    final Color textoP = _esModoOscuro ? Colors.white : const Color(0xFF0F172A);

    final bool? continuar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        icon: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.orange.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.phone_iphone_rounded,
            color: Colors.orange,
            size: 32,
          ),
        ),
        title: Text(
          'Archivo para Android',
          textAlign: TextAlign.center,
          style: GoogleFonts.dmSans(
            color: textoP,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Estás en un iPhone. El archivo que se descargará es un APK, '
              'que solo se puede instalar en dispositivos Android.',
              textAlign: TextAlign.center,
              style: GoogleFonts.dmSans(
                color: _esModoOscuro ? Colors.white70 : Colors.black54,
                fontSize: 14,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'En iOS la app estará disponible próximamente en el App Store. '
              '¿Aun así quieres descargar el APK?',
              textAlign: TextAlign.center,
              style: GoogleFonts.dmSans(
                color: _esModoOscuro ? Colors.white54 : Colors.black45,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(
                color: _esModoOscuro ? Colors.white54 : Colors.grey,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _colorPrimario,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Descargar APK',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (continuar == true) {
      await launchUrl(Uri.parse(apk), mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _revisarEstatusActualizacionOTA() async {
    if (kIsWeb) return;
    try {
      var doc = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('banner_emergente')
          .get();
      if (!mounted) return;
      if (doc.exists && doc.data() != null && doc.data()!['activo'] == true) {
        var data = doc.data()!;
        _evaluarYMostrarOTA(data);
      }
    } catch (_) {}
  }

  void _evaluarYMostrarOTA(Map<String, dynamic> data) {
    if (!mounted || kIsWeb) return;
    final bool esActualizacion = data['es_actualizacion'] == true;
    if (esActualizacion) {
      final String versionExigida = (data['version_requerida'] ?? '')
          .toString()
          .trim();
      if (versionExigida.isEmpty) return;
      final bool estaDesactualizado = _evaluarMatematicaVersiones(
        _versionActual,
        versionExigida,
      );
      if (estaDesactualizado) {
        unawaited(_lanzarModalOTA(data, desactualizado: true));
      }
    } else {
      // Aviso general (sin forzar por versión).
      unawaited(_lanzarModalOTA(data, desactualizado: false));
    }
  }

  bool _evaluarMatematicaVersiones(String local, String remota) {
    try {
      List<int> l = local
          .split('+')[0]
          .trim()
          .split('.')
          .map((e) => int.tryParse(e) ?? 0)
          .toList();
      List<int> r = remota
          .split('+')[0]
          .trim()
          .split('.')
          .map((e) => int.tryParse(e) ?? 0)
          .toList();
      for (int i = 0; i < 3; i++) {
        int x = i < l.length ? l[i] : 0;
        int y = i < r.length ? r[i] : 0;
        if (x < y) return true;
        if (x > y) return false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _lanzarModalOTA(
    Map<String, dynamic> data, {
    required bool desactualizado,
  }) async {
    bool esActualizacion = data['es_actualizacion'] ?? false;
    String apkUrl = data['apk_url'] ?? '';
    bool obligatorio = desactualizado ? (data['obligatorio'] ?? false) : false;
    final double maxW = MediaQuery.of(context).size.width;

    await showDialog(
      context: context,
      barrierDismissible: !obligatorio,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: _esModoOscuro
              ? const Color(0xFF1E293B)
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          contentPadding: EdgeInsets.zero,
          content: SizedBox(
            width: maxW * 0.85,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (data['imageUrl']?.toString().isNotEmpty ?? false)
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: CachedNetworkImage(
                      imageUrl: urlImagenOptimizada(data['imageUrl']),
                      fit: BoxFit.cover,
                      height: 170,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    children: [
                      Text(
                        data['titulo'] ?? 'Comunicado',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.philosopher(
                          color: _esModoOscuro
                              ? Colors.white
                              : const Color(0xFF0F172A),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        data['mensaje'] ?? '',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          color: _esModoOscuro
                              ? Colors.white54
                              : Colors.black54,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 25),
                      if (_descargandoActualizacion)
                        Column(
                          children: [
                            LinearProgressIndicator(
                              value: _progresoDescarga,
                              color: _colorPrimario,
                              backgroundColor: _esModoOscuro
                                  ? Colors.white12
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${(_progresoDescarga * 100).toInt()}%',
                              style: GoogleFonts.dmSans(
                                color: _esModoOscuro
                                    ? Colors.white54
                                    : Colors.black54,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        )
                      else ...[
                        if (esActualizacion && obligatorio)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _colorPrimario,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () async {
                                setModalState(
                                  () => _descargandoActualizacion = true,
                                );
                                await _ejecutarDescargaEInstalacionAPK(
                                  apkUrl,
                                  onProgress: (p) => setModalState(
                                    () => _progresoDescarga = p,
                                  ),
                                );
                              },
                              child: Text(
                                'ACTUALIZAR AHORA',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        if (!obligatorio && apkUrl.isNotEmpty)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _colorPrimario,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () async {
                                setModalState(
                                  () => _descargandoActualizacion = true,
                                );
                                await _ejecutarDescargaEInstalacionAPK(
                                  apkUrl,
                                  onProgress: (p) => setModalState(
                                    () => _progresoDescarga = p,
                                  ),
                                );
                              },
                              child: Text(
                                'DESCARGAR',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        if (!obligatorio && apkUrl.isEmpty)
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _colorPrimario,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => Navigator.pop(context),
                              child: Text(
                                'ENTENDIDO',
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _ejecutarDescargaEInstalacionAPK(
    String apkUrl, {
    void Function(double progress)? onProgress,
  }) async {
    try {
      if (apkUrl.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Enlace de actualización no disponible.',
              style: GoogleFonts.dmSans(),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        setState(() {
          _descargandoActualizacion = false;
          _progresoDescarga = 0.0;
        });
        return;
      }

      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/MIBOJO_Update.apk';
      final dio = Dio();

      await dio.download(
        apkUrl,
        filePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final p = received / total;
            setState(() {
              _progresoDescarga = p;
            });
            onProgress?.call(p);
          }
        },
      );

      await OpenFilex.open(filePath);

      setState(() {
        _descargandoActualizacion = false;
        _progresoDescarga = 0.0;
      });
    } catch (e) {
      debugPrint('Error en la descarga OTA: $e');
      setState(() {
        _descargandoActualizacion = false;
        _progresoDescarga = 0.0;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error al descargar la actualización.',
              style: GoogleFonts.dmSans(),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ===========================================================================
  // CARTERA ANUNCIOS
  // ===========================================================================

  void _mostrarCarteleraAnuncios(
    List<dynamic> cartelera,
    Color background,
    Color card,
    Color textoP,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('anuncios_vistos_count', cartelera.length);

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CarteleraBottomSheet(
        cartelera: cartelera,
        background: background,
        card: card,
        textoP: textoP,
        esModoOscuro: _esModoOscuro,
        onVerImagen: _mostrarImagenCarteleraCompleta,
      ),
    );
  }

  void _mostrarImagenCarteleraCompleta(String imageUrl) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: CachedNetworkImage(
              imageUrl: urlImagenOptimizada(imageUrl),
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // WHATSAPP SOPORTE
  // ===========================================================================

  void _mostrarOpcionesWhatsApp(
    List<dynamic> canales,
    Color background,
    Color card,
    Color textoP,
  ) {
    if (canales.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'No hay canales de soporte disponibles.',
            style: GoogleFonts.dmSans(),
          ),
          backgroundColor: Colors.orangeAccent,
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
              'Soporte Mi Bojo',
              style: GoogleFonts.philosopher(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textoP,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Selecciona un canal para contactarnos',
              style: GoogleFonts.dmSans(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 20),
            ...canales.map((canal) {
              final nombre = canal['nombre'] ?? 'Canal';
              final numero = canal['numero'] ?? '';
              final icono = canal['icono'] ?? 'ðŸ’¬';
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    _lanzarWhatsApp(numero);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Text(icono, style: const TextStyle(fontSize: 24)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nombre,
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: textoP,
                                ),
                              ),
                              Text(
                                numero,
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  color: Colors.black45,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chat_bubble_rounded,
                          color: _colorPrimario,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _lanzarWhatsApp(String numero) async {
    final normalizado = normalizarTelefonoWhatsApp(numero);
    if (normalizado.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$normalizado');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo abrir WhatsApp.',
              style: GoogleFonts.dmSans(),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // ===========================================================================
  // NOSOTROS / COOPERATIVA
  // ===========================================================================

  void _mostrarInfoCooperativa(
    Map<String, dynamic> data,
    Color background,
    Color textoP,
  ) {
    final info = data['info_cooperativa'] ?? {};
    final nombre = info['nombre'] ?? 'Mi Bojo';
    final mision = info['mision'] ?? '';
    final vision = info['vision'] ?? '';
    final direccion = info['direccion'] ?? '';
    final telefono = info['telefono'] ?? '';
    final email = info['email'] ?? '';
    final horario = info['horario'] ?? '';
    final terminos = info['terminos_condiciones'] ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        builder: (_, controller) => Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _esModoOscuro ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: controller,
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
                nombre,
                style: GoogleFonts.philosopher(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: textoP,
                ),
              ),
              const SizedBox(height: 24),
              if (mision.isNotEmpty) ...[
                _infoSeccion('Misión', mision, textoP),
                const SizedBox(height: 16),
              ],
              if (vision.isNotEmpty) ...[
                _infoSeccion('Visión', vision, textoP),
                const SizedBox(height: 16),
              ],
              if (direccion.isNotEmpty) ...[
                _infoItem(
                  Icons.location_on_outlined,
                  'Dirección',
                  direccion,
                  textoP,
                ),
                const SizedBox(height: 10),
              ],
              if (telefono.isNotEmpty) ...[
                _infoItem(Icons.phone_outlined, 'Teléfono', telefono, textoP),
                const SizedBox(height: 10),
              ],
              if (email.isNotEmpty) ...[
                _infoItem(Icons.email_outlined, 'Email', email, textoP),
                const SizedBox(height: 10),
              ],
              if (horario.isNotEmpty) ...[
                _infoItem(
                  Icons.access_time_rounded,
                  'Horario',
                  horario,
                  textoP,
                ),
                const SizedBox(height: 16),
              ],
              if (terminos.isNotEmpty) ...[
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    _abrirEnlaceExterno(terminos);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _colorPrimario.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.description_outlined,
                          color: _colorPrimario,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Términos y Condiciones',
                            style: GoogleFonts.dmSans(
                              color: _colorPrimario,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.open_in_new_rounded,
                          color: _colorPrimario,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoSeccion(String titulo, String contenido, Color textoP) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: GoogleFonts.philosopher(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: _colorPrimario,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          contenido,
          style: GoogleFonts.dmSans(
            fontSize: 13,
            color: _esModoOscuro ? Colors.white70 : Colors.black54,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _infoItem(IconData icon, String label, String valor, Color textoP) {
    return Row(
      children: [
        Icon(icon, color: _colorPrimario, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.dmSans(fontSize: 11, color: Colors.black45),
              ),
              Text(
                valor,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: textoP,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _abrirEnlaceExterno(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    if (!_configCargada) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator(color: _colorPrimario)),
      );
    }

    final data = _configData;
    final size = MediaQuery.of(context).size;
    final isWide = size.width > 700;

    final Color background = _esModoOscuro
        ? const Color(0xFF0F172A)
        : const Color(0xFFF2F7F2);
    final Color card = _esModoOscuro ? const Color(0xFF1E293B) : Colors.white;
    final Color textoP = _esModoOscuro ? Colors.white : const Color(0xFF0F172A);
    final Color textoS = _esModoOscuro ? Colors.white60 : Colors.black54;

    List<dynamic> carteleraInformativa = (data['fotos_informativas'] ?? [])
        .where((item) => item is Map && item['activo'] != false)
        .toList();
    List<dynamic> canalesSoporte = data['numeros_whatsapp'] ?? [];
    final msgDia = data['mensaje_del_dia'] ?? '';

    Widget body;
    switch (_currentNavIndex) {
      case 1:
        body = const CatalogoScreen();
        break;
      case 2:
        body = MisPedidosScreen(
          onBack: () {
            if (mounted) {
              setState(() => _currentNavIndex = 0);
            }
          },
        );
        break;
      case 3:
        body = _nombreCliente.isNotEmpty
            ? PerfilClienteScreen(
                onBack: () {
                  if (mounted) {
                    setState(() => _currentNavIndex = 0);
                  }
                },
              )
            : LoginClienteScreen(
                onBack: () {
                  if (mounted) {
                    setState(() => _currentNavIndex = 0);
                  }
                },
              );
        break;
      default:
        body = _buildInicioBody(
          data: data,
          background: background,
          card: card,
          textoP: textoP,
          textoS: textoS,
          isWide: isWide,
          carteleraInformativa: carteleraInformativa,
          canalesSoporte: canalesSoporte,
          msgDia: msgDia,
        );
    }

    return PopScope(
      canPop: _currentNavIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentNavIndex != 0) {
          setState(() => _currentNavIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: _currentNavIndex == 0 ? background : null,
        body: body,
        bottomNavigationBar: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: _esModoOscuro
                ? const Color(0xFF1E293B).withValues(alpha: 0.95)
                : Colors.white.withValues(alpha: 0.95),
            border: Border(
              top: BorderSide(
                color: _esModoOscuro ? Colors.white10 : Colors.grey.shade200,
              ),
            ),
          ),
          child: SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _NavItem(
                  icon: Icons.home_rounded,
                  label: 'Inicio',
                  isSelected: _currentNavIndex == 0,
                  selectedColor: _colorPrimario,
                  onTap: () => _navigateTo(0),
                ),
                _NavItem(
                  icon: Icons.shopping_cart_rounded,
                  label: 'Mercado',
                  isSelected: _currentNavIndex == 1,
                  selectedColor: _colorPrimario,
                  onTap: () => _navigateTo(1),
                ),
                _NavItem(
                  icon: Icons.receipt_long_rounded,
                  label: 'Pedidos',
                  isSelected: _currentNavIndex == 2,
                  selectedColor: _colorPrimario,
                  onTap: () => _navigateTo(2),
                ),
                _NavItem(
                  icon: Icons.person_rounded,
                  label: 'Perfil',
                  isSelected: _currentNavIndex == 3,
                  selectedColor: _colorPrimario,
                  onTap: () => _navigateTo(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // BODY: INICIO
  // ===========================================================================
  Widget _buildInicioBody({
    required Map<String, dynamic> data,
    required Color background,
    required Color card,
    required Color textoP,
    required Color textoS,
    required bool isWide,
    required List<dynamic> carteleraInformativa,
    required List<dynamic> canalesSoporte,
    required String msgDia,
  }) {
    // El primer anuncio se muestra destacado en el Hero. No debe volver a
    // aparecer como la primera tarjeta de "Novedades".
    final novedadesInformativas = carteleraInformativa.length > 1
        ? carteleraInformativa.sublist(1)
        : <dynamic>[];

    return Column(
      children: [
        // ═══════════════════════════════════════════════════════════
        // TOP NAVBAR — Estilo web
        // ═══════════════════════════════════════════════════════════
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 40 : 16,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: card,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                // Logo
                GestureDetector(
                  onLongPress: _verificarContrasenaMaestra,
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/huacal.png',
                        color: _colorPrimario,
                        height: 22,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.eco_rounded,
                          color: _colorPrimario,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'MIBOJO',
                        style: GoogleFonts.philosopher(
                          color: _colorPrimario,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 16),

                // Sede selector (dropdown compacto)
                GestureDetector(
                  onTap: _mostrarSelectorSede,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _colorPrimario.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: _colorPrimario,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _sedeActual == 'sanare' ? 'Sanaré' : 'Bojó',
                          style: GoogleFonts.dmSans(
                            color: _colorPrimario,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: _colorPrimario,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),

                const Spacer(),

                // Buscador (desktop/web)
                if (isWide)
                  GestureDetector(
                    onTap: () => setState(() => _currentNavIndex = 1),
                    child: Container(
                      width: 260,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.grey.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, color: textoS, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Buscar productos...',
                            style: GoogleFonts.dmSans(
                              color: textoS,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (isWide) const SizedBox(width: 16),

                // Carrito
                GestureDetector(
                  onTap: () => setState(() => _currentNavIndex = 1),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.shopping_cart_outlined,
                      color: textoP,
                      size: 20,
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                // Perfil
                GestureDetector(
                  onTap: () {
                    if (_nombreCliente.isEmpty) {
                      _abrirLogin();
                    } else {
                      setState(() => _currentNavIndex = 3);
                    }
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _colorPrimario,
                      shape: BoxShape.circle,
                    ),
                    child: _nombreCliente.isNotEmpty
                        ? Center(
                            child: Text(
                              _nombreParaMostrar[0].toUpperCase(),
                              style: GoogleFonts.philosopher(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.person_outline_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // ═══════════════════════════════════════════════════════════
        // CONTENIDO SCROLLABLE
        // ═══════════════════════════════════════════════════════════
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: isWide ? 900 : 500),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: isWide ? 0 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),

                      // ═══════════════════════════════════════════
                      // WEB DOWNLOAD BANNER
                      // ═══════════════════════════════════════════
                      if (kIsWeb && _webBannerVisible && _webBannerData != null)
                        _buildWebDownloadBanner(card: card, textoP: textoP),

                      // ═══════════════════════════════════════════
                      // HERO BANNER — Imagen grande tipo web
                      // ═══════════════════════════════════════════
                      if (carteleraInformativa.isNotEmpty)
                        _buildHeroBanner(
                          cartelera: carteleraInformativa,
                          textoP: textoP,
                          textoS: textoS,
                        )
                      else
                        _buildHeroPlaceholder(textoP: textoP, textoS: textoS),

                      const SizedBox(height: 28),

                      // ═══════════════════════════════════════════
                      // NOVEDADES — Carrusel de anuncios
                      // ═══════════════════════════════════════════
                       if (novedadesInformativas.isNotEmpty) ...[
                        _buildNovedadesCarousel(
                          cartelera: novedadesInformativas,
                          card: card,
                          textoP: textoP,
                          textoS: textoS,
                        ),
                        const SizedBox(height: 20),
                      ],

                      // ═══════════════════════════════════════════
                      // MENSAJE DEL DÍA — Expandible
                      // ═══════════════════════════════════════════
                      if (msgDia.isNotEmpty)
                        _buildMensajeDelDiaExpandible(
                          msgDia: msgDia,
                          card: card,
                          textoP: textoP,
                          textoS: textoS,
                        ),

                      const SizedBox(height: 20),

                      // ═══════════════════════════════════════════
                      // PRODUCTOS DESTACADOS — Grid tipo e-commerce
                      // ═══════════════════════════════════════════
                      if (_productosDestacados.isNotEmpty) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Lo más pedido',
                              style: GoogleFonts.philosopher(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: textoP,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => _currentNavIndex = 1),
                              child: Text(
                                'Ver todo →',
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: _colorPrimario,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildProductosGrid(
                          productos: _productosDestacados,
                          card: card,
                          textoP: textoP,
                          textoS: textoS,
                          isWide: isWide,
                        ),
                      ],

                      const SizedBox(height: 28),

                      // ═══════════════════════════════════════════
                      // CARTELERA DE PRECIOS — Verduras y Frutería
                      // ═══════════════════════════════════════════
                      if (_productosVerduleria.isNotEmpty) ...[
                        _buildCarteleraPrecios(
                          productos: _productosVerduleria,
                          card: card,
                          textoP: textoP,
                          textoS: textoS,
                          isWide: isWide,
                        ),
                        const SizedBox(height: 28),
                      ],

                      // ═══════════════════════════════════════════
                      // ACCESOS RÁPIDOS — Minimalista
                      // ═══════════════════════════════════════════
                      Builder(
                        builder: (ctx) {
                          final bool mostrarDescargar =
                              kIsWeb &&
                              (_webBannerData?['apk_url'] ?? '')
                                  .toString()
                                  .isNotEmpty;
                          return Row(
                            children: [
                              Expanded(
                                child: _buildAccesoMinimal(
                                  icon: Icons.receipt_long_rounded,
                                  label: 'Mis pedidos',
                                  onTap: _abrirPedidos,
                                  color: _colorPrimario,
                                  card: card,
                                  textoP: textoP,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildAccesoMinimal(
                                  icon: Icons.qr_code_scanner_rounded,
                                  label: 'Escanear',
                                  onTap: _abrirEscaner,
                                  color: _colorSecundario,
                                  card: card,
                                  textoP: textoP,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildAccesoMinimal(
                                  icon: Icons.headset_mic_rounded,
                                  label: 'Servicios',
                                  onTap: () => _mostrarOpcionesWhatsApp(
                                    canalesSoporte,
                                    background,
                                    card,
                                    textoP,
                                  ),
                                  color: const Color(0xFF7A6AC6),
                                  card: card,
                                  textoP: textoP,
                                ),
                              ),
                              if (mostrarDescargar) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _buildAccesoMinimal(
                                    icon: Icons.download_rounded,
                                    label: 'Descargar',
                                    onTap: () {
                                      final String apk =
                                          (_webBannerData?['apk_url'] ?? '')
                                              .toString();
                                      unawaited(
                                        _descargarAppWeb(apkForzado: apk),
                                      );
                                    },
                                    color: const Color(0xFFE65100),
                                    card: card,
                                    textoP: textoP,
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 28),

                      // ═══════════════════════════════════════════
                      // SOBRE NOSOTROS — Footer tipo web
                      // ═══════════════════════════════════════════
                      _buildFooterNosotros(
                        data: data,
                        card: card,
                        textoP: textoP,
                        textoS: textoS,
                      ),

                      const SizedBox(height: 16),

                      Center(
                        child: Text(
                          'v$_versionActual',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: textoS.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // WEB DOWNLOAD BANNER
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildWebDownloadBanner({required Color card, required Color textoP}) {
    final String apkUrl = _webBannerData?['apk_url'] ?? '';
    final String titulo =
        _webBannerData?['titulo'] ?? 'Descarga la app para mejor experiencia';
    final bool esIOS = _esIOSWeb();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_colorPrimario, _colorPrimario.withValues(alpha: 0.85)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: _colorPrimario.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              esIOS ? Icons.phone_iphone_rounded : Icons.phone_android_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo,
                  style: GoogleFonts.dmSans(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (esIOS)
                  Text(
                    'Próximamente en App Store',
                    style: GoogleFonts.dmSans(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (!esIOS)
            GestureDetector(
              onTap: () => unawaited(_descargarAppWeb(apkForzado: apkUrl)),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Descargar',
                  style: GoogleFonts.dmSans(
                    color: _colorPrimario,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          if (esIOS)
            GestureDetector(
              onTap: () => unawaited(_descargarAppWeb(apkForzado: apkUrl)),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Info APK',
                  style: GoogleFonts.dmSans(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _dismissWebBanner,
            child: Icon(Icons.close_rounded, color: Colors.white70, size: 18),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // HERO BANNER
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildHeroBanner({
    required List<dynamic> cartelera,
    required Color textoP,
    required Color textoS,
  }) {
    final item = cartelera.first;
    final imageUrl = item['url'] ?? item['imageUrl'] ?? '';
    final titulo = item['titulo'] ?? '';
    final descripcion = item['descripcion'] ?? '';

    return GestureDetector(
      onTap: () {
        if (imageUrl.isNotEmpty) _mostrarImagenCarteleraCompleta(imageUrl);
      },
      child: Container(
        width: double.infinity,
        height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: _colorPrimario.withValues(alpha: 0.06),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: urlImagenOptimizada(imageUrl),
                fit: BoxFit.cover,
                placeholder: (_, __) =>
                    Container(color: _colorPrimario.withValues(alpha: 0.06)),
                errorWidget: (_, __, ___) => Container(
                  color: _colorPrimario.withValues(alpha: 0.06),
                  child: Icon(
                    Icons.image_outlined,
                    color: _colorPrimario,
                    size: 48,
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      _colorPrimario,
                      _colorPrimario.withValues(alpha: 0.8),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.eco_rounded, color: Colors.white, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        'MIBOJO',
                        style: GoogleFonts.philosopher(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // Overlay gradient
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.5),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            // Texto
            if (titulo.isNotEmpty || descripcion.isNotEmpty)
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (titulo.isNotEmpty)
                      Text(
                        titulo,
                        style: GoogleFonts.philosopher(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    if (descripcion.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        descripcion,
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroPlaceholder({required Color textoP, required Color textoS}) {
    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_colorPrimario, _colorPrimario.withValues(alpha: 0.85)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: 20,
            bottom: 20,
            child: Icon(
              Icons.shopping_bag_rounded,
              color: Colors.white.withValues(alpha: 0.2),
              size: 80,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Tu mercado,\na tu manera.',
                  style: GoogleFonts.philosopher(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _abrirTienda,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'HACER MI MERCADO',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: _colorPrimario,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // GRID DE PRODUCTOS — Tipo e-commerce
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildProductosGrid({
    required List<Map<String, dynamic>> productos,
    required Color card,
    required Color textoP,
    required Color textoS,
    required bool isWide,
  }) {
    final columnas = isWide ? 4 : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columnas,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.75,
      ),
      itemCount: productos.length,
      itemBuilder: (context, index) {
        final p = productos[index];
        return _buildProductoCard(
          producto: p,
          card: card,
          textoP: textoP,
          textoS: textoS,
        );
      },
    );
  }

  Widget _buildProductoCard({
    required Map<String, dynamic> producto,
    required Color card,
    required Color textoP,
    required Color textoS,
  }) {
    final imageUrl = producto['imageUrl'] ?? '';
    final nombre = producto['nombre'] ?? '';
    final precio = (producto['precio'] ?? 0).toDouble();
    final unidad = producto['unidad'] ?? '';
    final stock = (producto['stock'] ?? 999).toDouble();

    return GestureDetector(
      onTap: _abrirTienda,
      child: Container(
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Imagen
            Expanded(
              child: Container(
                width: double.infinity,
                color: _colorPrimario.withValues(alpha: 0.04),
                child: imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: urlImagenOptimizada(imageUrl),
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Center(
                          child: Icon(
                            Icons.image_outlined,
                            color: _colorPrimario.withValues(alpha: 0.3),
                            size: 32,
                          ),
                        ),
                        errorWidget: (_, __, ___) => Center(
                          child: Icon(
                            Icons.eco_rounded,
                            color: _colorPrimario.withValues(alpha: 0.3),
                            size: 32,
                          ),
                        ),
                      )
                    : Center(
                        child: Icon(
                          Icons.eco_rounded,
                          color: _colorPrimario.withValues(alpha: 0.3),
                          size: 32,
                        ),
                      ),
              ),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre,
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textoP,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        'Bs. ${precio.toStringAsFixed(2)}',
                        style: GoogleFonts.dmSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: _colorSecundario,
                        ),
                      ),
                      const Spacer(),
                      if (stock > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _colorPrimario.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '/ $unidad',
                            style: GoogleFonts.dmSans(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: _colorPrimario,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // CARTELERA DE PRECIOS — Verduras y Frutería
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildCarteleraPrecios({
    required List<Map<String, dynamic>> productos,
    required Color card,
    required Color textoP,
    required Color textoS,
    required bool isWide,
  }) {
    final verduras = productos
        .where((p) => p['categoria'] == 'VERDURAS')
        .toList();
    final fruteria = productos
        .where((p) => p['categoria'] == 'FRUTERIA')
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.storefront_rounded,
                color: Color(0xFF4CAF50),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Cartelera de Precios',
              style: GoogleFonts.philosopher(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: textoP,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Verduras y frutería — precios de referencia',
          style: GoogleFonts.dmSans(fontSize: 12, color: textoS),
        ),
        const SizedBox(height: 14),
        if (verduras.isNotEmpty) ...[
          _buildSubseccionCartelera(
            titulo: 'Verduras',
            icono: Icons.eco_rounded,
            productos: verduras,
            card: card,
            textoP: textoP,
            textoS: textoS,
            isWide: isWide,
          ),
          const SizedBox(height: 16),
        ],
        if (fruteria.isNotEmpty)
          _buildSubseccionCartelera(
            titulo: 'Frutería',
            icono: Icons.apple_rounded,
            productos: fruteria,
            card: card,
            textoP: textoP,
            textoS: textoS,
            isWide: isWide,
          ),
      ],
    );
  }

  Widget _buildSubseccionCartelera({
    required String titulo,
    required IconData icono,
    required List<Map<String, dynamic>> productos,
    required Color card,
    required Color textoP,
    required Color textoS,
    required bool isWide,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icono, color: _colorPrimario, size: 18),
              const SizedBox(width: 8),
              Text(
                titulo,
                style: GoogleFonts.dmSans(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textoP,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _colorPrimario.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${productos.length}',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _colorPrimario,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...productos.map(
            (p) => _buildFilaCartelera(
              producto: p,
              textoP: textoP,
              textoS: textoS,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilaCartelera({
    required Map<String, dynamic> producto,
    required Color textoP,
    required Color textoS,
  }) {
    final nombre = producto['nombre'] ?? '';
    final precio = (producto['precio'] ?? 0).toDouble();
    final unidad = producto['unidad'] ?? '';
    final esPorPeso = producto['seVendePorPeso'] ?? false;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.grey.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              nombre,
              style: GoogleFonts.dmSans(fontSize: 13, color: textoP),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          if (esPorPeso)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'por ${unidad.isNotEmpty ? unidad : 'kg'}',
                style: GoogleFonts.dmSans(
                  fontSize: 9,
                  color: Colors.orange.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(width: 8),
          Text(
            'Bs. ${precio.toStringAsFixed(2)}',
            style: GoogleFonts.dmSans(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: _colorSecundario,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '/ $unidad',
            style: GoogleFonts.dmSans(fontSize: 10, color: textoS),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // MENSAJE DEL DÍA
  // ═══════════════════════════════════════════════════════════════════
  // ═══════════════════════════════════════════════════════════════════
  // NOVEDADES — Carrusel horizontal de anuncios
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildNovedadesCarousel({
    required List<dynamic> cartelera,
    required Color card,
    required Color textoP,
    required Color textoS,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Novedades',
              style: GoogleFonts.philosopher(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textoP,
              ),
            ),
            if (cartelera.length > 1)
              GestureDetector(
                onTap: () => _mostrarCarteleraAnuncios(
                  cartelera,
                  _esModoOscuro
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFF2F7F2),
                  card,
                  textoP,
                ),
                child: Text(
                  'Ver todo',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _colorSecundario,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cartelera.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = cartelera[index];
              final imageUrl = item['url'] ?? item['imageUrl'] ?? '';
              final titulo = item['titulo'] ?? '';
              final descripcion = item['descripcion'] ?? '';
              return GestureDetector(
                onTap: () {
                  if (imageUrl.isNotEmpty) {
                    _mostrarImagenCarteleraCompleta(imageUrl);
                  } else {
                    _mostrarCarteleraAnuncios(
                      cartelera,
                      _esModoOscuro
                          ? const Color(0xFF0F172A)
                          : const Color(0xFFF2F7F2),
                      card,
                      textoP,
                    );
                  }
                },
                child: Container(
                  width: 280,
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(18),
                          ),
                          child: imageUrl.isNotEmpty
                              ? CachedNetworkImage(
                                  imageUrl: urlImagenOptimizada(imageUrl),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  placeholder: (_, __) => Container(
                                    color: _colorSecundario.withValues(
                                      alpha: 0.06,
                                    ),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: _colorSecundario,
                                      ),
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) => Container(
                                    color: _colorSecundario.withValues(
                                      alpha: 0.06,
                                    ),
                                    child: Icon(
                                      Icons.image_outlined,
                                      color: _colorSecundario,
                                      size: 36,
                                    ),
                                  ),
                                )
                              : Container(
                                  color: _colorSecundario.withValues(
                                    alpha: 0.08,
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.campaign_rounded,
                                      color: _colorSecundario,
                                      size: 36,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (titulo.isNotEmpty)
                              Text(
                                titulo,
                                style: GoogleFonts.dmSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: textoP,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (descripcion.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                descripcion,
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  color: textoS,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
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
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // MENSAJE DEL DÍA — Expandible, sin recortar texto
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildMensajeDelDiaExpandible({
    required String msgDia,
    required Color card,
    required Color textoP,
    required Color textoS,
  }) {
    return GestureDetector(
      onTap: () => _mostrarMensajeCompleto(msgDia, card, textoP),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _colorSecundario.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _colorSecundario.withValues(alpha: 0.12)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _colorSecundario.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.campaign_rounded,
                color: _colorSecundario,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mensaje del día',
                    style: GoogleFonts.dmSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: _colorSecundario,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    msgDia,
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textoP,
                      height: 1.4,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toca para leer completo →',
                    style: GoogleFonts.dmSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _colorSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Diálogo para mostrar mensaje completo
  void _mostrarMensajeCompleto(String msg, Color card, Color textoP) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: card,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _colorSecundario.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.campaign_rounded,
                  color: _colorSecundario,
                  size: 24,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Mensaje del día',
                style: GoogleFonts.philosopher(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textoP,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                msg,
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  color: textoP,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    backgroundColor: _colorSecundario.withValues(alpha: 0.1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    'Entendido',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.bold,
                      color: _colorSecundario,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // ACCESO MÍNIMO — Botones limpios
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildAccesoMinimal({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color color,
    required Color card,
    required Color textoP,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.12)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textoP,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // FOOTER / NOSOTROS — Estilo web
  // ═══════════════════════════════════════════════════════════════════
  Widget _buildFooterNosotros({
    required Map<String, dynamic> data,
    required Color card,
    required Color textoP,
    required Color textoS,
  }) {
    final info = data['info_cooperativa'] ?? {};
    final nombre = info['nombre'] ?? 'Mi Bojó';
    final mision = info['mision'] ?? '';
    final direccion = info['direccion'] ?? '';
    final telefono = info['telefono'] ?? '';

    return GestureDetector(
      onTap: () => _mostrarInfoCooperativa(data, card, textoP),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _colorPrimario.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: _colorPrimario.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _colorPrimario.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.eco_rounded,
                    color: _colorPrimario,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombre,
                        style: GoogleFonts.philosopher(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: textoP,
                        ),
                      ),
                      Text(
                        'Cooperativa de ahorro y crédito',
                        style: GoogleFonts.dmSans(fontSize: 11, color: textoS),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _colorPrimario.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Ver más',
                    style: GoogleFonts.dmSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _colorPrimario,
                    ),
                  ),
                ),
              ],
            ),
            if (mision.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                mision,
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  color: textoS,
                  height: 1.5,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (direccion.isNotEmpty || telefono.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _colorPrimario.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    if (direccion.isNotEmpty) ...[
                      Icon(
                        Icons.location_on_outlined,
                        color: _colorPrimario,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          direccion,
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: textoS,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    if (direccion.isNotEmpty && telefono.isNotEmpty)
                      const SizedBox(width: 12),
                    if (telefono.isNotEmpty) ...[
                      Icon(
                        Icons.phone_outlined,
                        color: _colorPrimario,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        telefono,
                        style: GoogleFonts.dmSans(fontSize: 11, color: textoS),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  // SELECTOR DE SEDE — Dropdown inline
  // ═══════════════════════════════════════════════════════════════════
  void _mostrarSelectorSede() {
    final Color card = _esModoOscuro ? const Color(0xFF1E293B) : Colors.white;
    final Color textoP = _esModoOscuro ? Colors.white : const Color(0xFF0F172A);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Cambiar sede',
              style: GoogleFonts.philosopher(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: textoP,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Los productos pueden variar por sede',
              style: GoogleFonts.dmSans(
                fontSize: 12,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 20),
            _SedeOption(
              nombre: 'Sanaré',
              subtitulo: 'Casco Central',
              icon: Icons.location_city_rounded,
              color: _colorPrimario,
              isSelected: _sedeActual == 'sanare',
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('sede_preferida', 'sanare');
                if (mounted) {
                  setState(() => _sedeActual = 'sanare');
                  Navigator.pop(context);
                  _cargarProductosDestacados();
                  _cargarProductosVerduleria();
                }
              },
            ),
            const SizedBox(height: 10),
            _SedeOption(
              nombre: 'Bojó',
              subtitulo: 'Unión de Productores',
              icon: Icons.landscape_rounded,
              color: _colorSecundario,
              isSelected: _sedeActual == 'bojo',
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('sede_preferida', 'bojo');
                if (mounted) {
                  setState(() => _sedeActual = 'bojo');
                  Navigator.pop(context);
                  _cargarProductosDestacados();
                  _cargarProductosVerduleria();
                }
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// WIDGET: Nav Item (Bottom Navigation)
// =============================================================================
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.selectedColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? selectedColor : Colors.grey.shade400,
              size: 24,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? selectedColor : Colors.grey.shade400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// WIDGET: Cartelera Bottom Sheet (Premium)
// =============================================================================
class _CarteleraBottomSheet extends StatelessWidget {
  const _CarteleraBottomSheet({
    required this.cartelera,
    required this.background,
    required this.card,
    required this.textoP,
    required this.esModoOscuro,
    required this.onVerImagen,
  });

  final List<dynamic> cartelera;
  final Color background;
  final Color card;
  final Color textoP;
  final bool esModoOscuro;
  final void Function(String) onVerImagen;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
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

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Novedades',
                style: GoogleFonts.philosopher(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: textoP,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF6C00).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${cartelera.length} elemento${cartelera.length != 1 ? 's' : ''}',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFEF6C00),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Lista de elementos
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: cartelera.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = cartelera[index];
                final imageUrl = item['url'] ?? item['imageUrl'] ?? '';
                final titulo = item['titulo'] ?? 'Sin título';
                final descripcion = item['descripcion'] ?? '';

                return GestureDetector(
                  onTap: () {
                    if (imageUrl.isNotEmpty) onVerImagen(imageUrl);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        // Thumbnail
                        ClipRRect(
                          borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(16),
                          ),
                          child: SizedBox(
                            width: 90,
                            height: 90,
                            child: imageUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: urlImagenOptimizada(imageUrl),
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      color: Colors.grey.shade200,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      color: Colors.grey.shade200,
                                      child: Icon(
                                        Icons.image_outlined,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                                  )
                                : Container(
                                    color: const Color(
                                      0xFFEF6C00,
                                    ).withValues(alpha: 0.08),
                                    child: Icon(
                                      Icons.campaign_rounded,
                                      color: const Color(0xFFEF6C00),
                                      size: 28,
                                    ),
                                  ),
                          ),
                        ),
                        // Info
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  titulo,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: textoP,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (descripcion.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    descripcion,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12,
                                      color: esModoOscuro
                                          ? Colors.white54
                                          : Colors.black45,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        // Arrow
                        Padding(
                          padding: const EdgeInsets.only(right: 14),
                          child: Icon(
                            Icons.open_in_new_rounded,
                            color: esModoOscuro
                                ? Colors.white24
                                : Colors.grey.shade300,
                            size: 18,
                          ),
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
    );
  }
}

// =============================================================================
// WIDGET: Opción de sede para el selector inline
// =============================================================================
class _SedeOption extends StatelessWidget {
  final String nombre;
  final String subtitulo;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _SedeOption({
    required this.nombre,
    required this.subtitulo,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.06)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? color.withValues(alpha: 0.3)
                : Colors.grey.withValues(alpha: 0.15),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nombre,
                    style: GoogleFonts.dmSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    subtitulo,
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: color, size: 22),
          ],
        ),
      ),
    );
  }
}
