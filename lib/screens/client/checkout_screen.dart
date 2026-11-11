import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import '../../constants/pedido_estados.dart';
import '../../models/pedido.dart';
import '../../models/item_pedido.dart';
import '../../models/producto.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';
import 'login_cliente_screen.dart';
import 'pedido_detalle_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final TipoPedido tipo;
  final Map<String, double> carrito;
  final List<Map<String, dynamic>> itemsActivos;
  final double totalBs;
  final double totalUsd;
  final VoidCallback onOrdenCompletada;

  const CheckoutScreen({
    super.key,
    required this.tipo,
    required this.carrito,
    required this.itemsActivos,
    required this.totalBs,
    required this.totalUsd,
    required this.onOrdenCompletada,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _tp = Color(0xFF0F172A);
  static const _tm = Color(0xFF737B74);
  static const _bd = Color(0xFFE2E8E4);
  static const _pri = Color(0xFF2E7D32);

  final _svc = PedidoService();
  final _picker = ImagePicker();
  final _montoCtrl = TextEditingController();
  final _dirCtrl = TextEditingController();
  final _ubiCtrl = TextEditingController();
  final _celCtrl = TextEditingController();
  final _referenciaCtrl = TextEditingController();
  final _titularCtrl = TextEditingController();
  final _metodosPagoController = PageController(viewportFraction: .86);

  String _ced = '', _nom = '', _tok = '', _sed = 'Sanare';
  String _metodo = 'transferencia', _moneda = 'bs';
  String _bancoDestino = '';
  double _monto = 0;
  Map<String, dynamic>? _caja;
  List<Map<String, dynamic>> _cajas = [], _zonas = [];
  String? _errorZonasCheckout;
  String? _zonaId;
  String? _zonaPreferidaId;
  bool _cargando = true, _cargandoZonas = true, _enviando = false;
  XFile? _comprobante;
  String _pedidoId = '', _pedidoCodigo = '', _pedidoCodigoEntrega = '';

  // Delivery-specific
  int _paso = 0;
  TipoPedido _tipoSeleccionado = TipoPedido.apartado;
  List<Map<String, dynamic>> _deliveryDisponibles = [];
  bool _cargandoDelivery = true;
  bool _errorDisponibilidadDelivery = false;
  bool _buscandoGPS = false;

  bool get _esDel => _tipoSeleccionado == TipoPedido.delivery;

  @override
  void initState() {
    super.initState();
    _tipoSeleccionado = widget.tipo;
    if (!SessionService().esCliente) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const LoginClienteScreen()),
        );
        if (result != true || !SessionService().esCliente) {
          if (mounted) Navigator.pop(context);
          return;
        }
        await _inicializarCheckout();
      });
      return;
    }
    _inicializarCheckout();
  }

  Future<void> _inicializarCheckout() async {
    await _cargarDatos();
    await _buscarCajas();
    if (_tipoSeleccionado == TipoPedido.delivery && mounted) {
      await Future.wait([_cargarDisponibilidadDelivery(), _buscarZonas()]);
      if (mounted &&
          _deliveryDisponibles.isEmpty &&
          !_errorDisponibilidadDelivery) {
        _mostrarDialogoSinDelivery();
      }
    }
  }

  @override
  void dispose() {
    _montoCtrl.dispose();
    _dirCtrl.dispose();
    _ubiCtrl.dispose();
    _celCtrl.dispose();
    _referenciaCtrl.dispose();
    _titularCtrl.dispose();
    _metodosPagoController.dispose();
    super.dispose();
  }

  // ─── DATA ───────────────────────────────────────────────────────

  Future<void> _cargarDatos() async {
    final session = SessionService();
    final p = await SharedPreferences.getInstance();
    setState(() {
      _ced = session.clienteCedula;
      _nom = session.clienteNombre;
      _tok = p.getString('cliente_fcm_token') ?? '';
      final raw = p.getString('sede_preferida') ?? 'sanare';
      _sed = raw[0].toUpperCase() + raw.substring(1);
      _dirCtrl.text = p.getString('cliente_direccion') ?? '';
      _zonaPreferidaId = p.getString('cliente_zona');
      _celCtrl.text = p.getString('cliente_celular') ?? '';
      // Pre-cargar ubicación guardada del perfil si existe
      final ubiGuardada = p.getString('cliente_ubicacion') ?? '';
      if (_ubiCtrl.text.trim().isEmpty && ubiGuardada.isNotEmpty) {
        _ubiCtrl.text = ubiGuardada;
      }
    });
  }

  Future<void> _buscarCajas() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('cajas_abiertas')
          .where('sede', isEqualTo: _sed)
          .where('estado', isEqualTo: 'abierta')
          .get();
      if (snap.docs.isEmpty) {
        _cajas = [];
      } else {
        _cajas = snap.docs.map((d) {
          final data = d.data();
          final sid = data['socio_id'] as String;
          return {
            'caja_id': d.id,
            'socio_id': sid,
            'socio_nombre': data['socio_nombre'] ?? 'Sin nombre',
            'fecha_apertura': data['fecha_apertura'],
            'pago_movil': data['pago_movil'] ?? '',
          };
        }).toList();
      }
    } catch (_) {
      _cajas = [];
    }
    if (mounted) setState(() => _cargando = false);
  }

  Future<void> _buscarZonas() async {
    if (mounted) {
      setState(() {
        _cargandoZonas = true;
        _errorZonasCheckout = null;
      });
    }
    try {
      final snap = await FirebaseFirestore.instance
          .collection('delivery_zonas')
          .get();
      _zonas =
          snap.docs
              .map((d) => {'id': d.id, ...d.data()})
              .where((z) => z['activo'] != false)
              .toList()
            ..sort((a, b) => (a['nombre'] ?? '').compareTo(b['nombre'] ?? ''));

      if (_zonaId == null &&
          _zonaPreferidaId != null &&
          _zonas.any((z) => z['id'] == _zonaPreferidaId)) {
        _zonaId = _zonaPreferidaId;
      }
    } catch (error) {
      _zonas = [];
      _errorZonasCheckout = error is FirebaseException &&
              error.code == 'permission-denied'
          ? 'No pudimos consultar las zonas por permisos de lectura.'
          : 'No pudimos cargar las zonas. Revisa tu conexión e inténtalo de nuevo.';
    }
    if (mounted) setState(() => _cargandoZonas = false);
  }

  Widget _selectorZonasCheckout() {
    if (_cargandoZonas) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorZonasCheckout != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _errorZonasCheckout!,
            style: GoogleFonts.dmSans(color: Colors.red.shade700, fontSize: 12),
          ),
          TextButton.icon(
            onPressed: _buscarZonas,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Volver a cargar las zonas'),
          ),
        ],
      );
    }
    if (_zonas.isEmpty) {
      return Text(
        'No hay zonas de delivery activas en este momento. Puedes elegir retiro en sede.',
        style: GoogleFonts.dmSans(color: _tm, fontSize: 12, height: 1.4),
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: _zonaId,
      dropdownColor: _card,
      icon: Icon(
        Icons.keyboard_arrow_down_rounded,
        color: Colors.orange.shade700,
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: _card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
      hint: Text(
        'Selecciona tu sector…',
        style: TextStyle(color: Colors.grey.shade400),
      ),
      items: _zonas
          .map(
            (zona) => DropdownMenuItem<String>(
              value: zona['id'],
              child: Text(
                "${zona['nombre'] ?? 'Zona'} (\$${((zona['costo_usd'] ?? 0) as num).toStringAsFixed(2)})",
                style: TextStyle(color: _tp),
              ),
            ),
          )
          .toList(),
      onChanged: (value) => setState(() => _zonaId = value),
    );
  }

  Future<void> _cargarDisponibilidadDelivery() async {
    if (mounted) {
      setState(() {
        _cargandoDelivery = true;
        _errorDisponibilidadDelivery = false;
      });
    }
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable('consultarDisponibilidadDelivery')
          .call({'sede': _sed})
          .timeout(const Duration(seconds: 12));
      final data = Map<String, dynamic>.from(result.data as Map);
      final disponibles = data['disponibles'];
      _deliveryDisponibles = disponibles is List
          ? disponibles
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList()
          : [];
    } catch (e) {
      debugPrint('Error cargando disponibilidad delivery: $e');
      _deliveryDisponibles = [];
      _errorDisponibilidadDelivery = true;
    }
    if (mounted) setState(() => _cargandoDelivery = false);
  }

  int get _deliveryDisponiblesEnZona {
    if (_zonaId == null) return _deliveryDisponibles.length;
    return _deliveryDisponibles.where((socio) {
      final zonas = socio['zona_ids'];
      if (zonas is! List || zonas.isEmpty) return true;
      return zonas.map((e) => e.toString()).contains(_zonaId);
    }).length;
  }

  Map<String, dynamic> get _zonaSel => _esDel && _zonaId != null
      ? _zonas.firstWhere((z) => z['id'] == _zonaId, orElse: () => {})
      : {};

  double get _tasa =>
      widget.totalUsd > 0 ? (widget.totalBs / widget.totalUsd) : 1.0;

  // Flete base de la zona (sin cargo por bultos)
  double get _fleteBaseUsd =>
      _esDel ? ((_zonaSel['costo_usd'] ?? 0) as num).toDouble() : 0.0;

  // Total de bultos completos detectados automáticamente en el carrito
  int get _bultosTotales {
    if (!_esDel) return 0;
    int total = 0;
    for (final item in widget.itemsActivos) {
      final p = item['producto'];
      if (p is! Producto) continue;
      final cant = (item['cantidad'] as num).toDouble();
      total += p.bultosCompletos(cant);
    }
    return total;
  }

  int get _bultosGratis =>
      _esDel ? (((_zonaSel['bultos_gratis'] ?? 0) as num).toInt()) : 0;

  double get _cargoBultosUsd {
    if (!_esDel) return 0;
    final extras = _bultosTotales - _bultosGratis;
    if (extras <= 0) return 0;
    final porBulto = ((_zonaSel['costo_adicional_bulto_usd'] ?? 0) as num)
        .toDouble();
    return extras * porBulto;
  }

  double get _fleteUsd => _fleteBaseUsd + _cargoBultosUsd;
  double get _fleteBs => _fleteUsd * _tasa;
  double get _baseUsd => widget.totalUsd + _fleteUsd;
  double get _baseBs => widget.totalBs + _fleteBs;
  double get _igtfUsd =>
      (_metodo == 'efectivo' && _moneda == 'usd') ? _baseUsd * 0.03 : 0.0;
  double get _igtfBs => _igtfUsd * _tasa;
  double get _totalUsd => _baseUsd + _igtfUsd;
  double get _totalBs => _baseBs + _igtfBs;
  double get _vuelto {
    if (_metodo != 'efectivo' || _monto <= 0) return 0;
    final v = _monto - (_moneda == 'usd' ? _totalUsd : _totalBs);
    return v > 0 ? v : 0;
  }

  String _datoPagoMovil(Iterable<String> etiquetas) {
    final raw = _caja?['pago_movil']?.toString() ?? '';
    for (final linea in raw.split(RegExp(r'[\n;|]+'))) {
      final separador = linea.indexOf(':');
      if (separador < 0) continue;
      final etiqueta = linea.substring(0, separador).trim().toLowerCase();
      if (etiquetas.any((buscada) => etiqueta == buscada.toLowerCase())) {
        return linea.substring(separador + 1).trim();
      }
    }
    return '';
  }

  Future<void> _copiarDato(String etiqueta, String valor) async {
    if (valor.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: valor.trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$etiqueta copiado.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _botonCopiarDato(String etiqueta, String valor) => OutlinedButton.icon(
    onPressed: valor.trim().isEmpty ? null : () => _copiarDato(etiqueta, valor),
    icon: const Icon(Icons.copy_rounded, size: 15),
    label: Text('Copiar $etiqueta'),
    style: OutlinedButton.styleFrom(
      foregroundColor: _pri,
      visualDensity: VisualDensity.compact,
      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );

  void _seleccionarMetodoEnCarrusel(int indice) {
    if (indice == 3) return; // Cashea todavía no está habilitado.
    if (indice == 2 && _esDel) {
      _snack('El punto está disponible para pedidos con retiro en sede.');
      _metodosPagoController.animateToPage(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      return;
    }
    if (_metodosPagoController.hasClients &&
        _metodosPagoController.page?.round() != indice) {
      _metodosPagoController.animateToPage(
        indice,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
    setState(() {
      _metodo = switch (indice) {
        1 => 'efectivo',
        2 => 'punto',
        _ => 'transferencia',
      };
    });
  }

  // ─── ACTIONS ────────────────────────────────────────────────────

  void _siguientePaso() {
    setState(() {
      if (_paso == 2) {
        _paso = _esDel ? 3 : 4;
      } else {
        _paso++;
      }
    });
  }

  void _pasoAnterior() {
    setState(() {
      if (_paso == 5) {
        _paso = 4;
      } else if (_paso == 4) {
        _paso = _esDel ? 3 : 2;
      } else if (_paso == 3) {
        _paso = 2;
      } else {
        _paso--;
      }
    });
  }

  Future<void> _obtenerUbicacionGPS() async {
    setState(() => _buscandoGPS = true);
    try {
      bool servicio = await Geolocator.isLocationServiceEnabled();
      if (!servicio) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Activa los servicios de ubicación (GPS) en tu dispositivo.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        setState(() => _buscandoGPS = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Por favor otorga permiso al GPS.')),
            );
          }
          setState(() => _buscandoGPS = false);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Permiso de ubicación bloqueado. Actívalo en Ajustes del teléfono.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        setState(() => _buscandoGPS = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      ).timeout(const Duration(seconds: 25));

      setState(() {
        _ubiCtrl.text =
            "https://www.google.com/maps/search/?api=1&query=${position.latitude},${position.longitude}";
        _buscandoGPS = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ubicación obtenida exitosamente.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on TimeoutException {
      setState(() => _buscandoGPS = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tiempo agotado buscando satélites. Intenta de nuevo.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      debugPrint('GPS checkout error: $e');
      setState(() => _buscandoGPS = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo obtener la ubicación. Revisa el GPS e intenta de nuevo.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String?> _subirCloudinary(XFile f) async {
    try {
      var req = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/dts6ffc64/image/upload'),
      );
      req.fields['upload_preset'] = 'bojo_pagos';
      req.files.add(
        http.MultipartFile.fromBytes(
          'file',
          await f.readAsBytes(),
          filename: f.name,
        ),
      );
      final res = await req.send();
      if (res.statusCode == 200) {
        return jsonDecode(
          String.fromCharCodes(await res.stream.toBytes()),
        )['secure_url'];
      }
    } catch (_) {}
    return null;
  }

  void _snack(String msg, {bool err = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: err ? Colors.red : _pri),
    );
  }

  String _fmtFecha(dynamic ts) {
    if (ts == null) return '';
    final f = ts is Timestamp ? ts.toDate() : (ts is DateTime ? ts : null);
    if (f == null) return '';
    final d = DateTime.now().difference(f);
    if (d.inMinutes < 60) return 'Hace ${d.inMinutes}m';
    if (d.inHours < 24) return 'Hace ${d.inHours}h';
    return '${f.day}/${f.month} ${f.hour}:${f.minute.toString().padLeft(2, '0')}';
  }

  void _seleccionarTipo(TipoPedido tipo) async {
    setState(() {
      _tipoSeleccionado = tipo;
      if (tipo == TipoPedido.delivery && _metodo == 'punto') {
        _metodo = 'transferencia';
      }
      _cargandoDelivery = tipo == TipoPedido.delivery;
      _deliveryDisponibles = [];
      _zonaId = null;
    });

    if (tipo == TipoPedido.delivery) {
      await Future.wait([_cargarDisponibilidadDelivery(), _buscarZonas()]);
    }
  }

  void _mostrarDialogoSinDelivery() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Sin Repartidores',
          style: GoogleFonts.philosopher(
            fontWeight: FontWeight.bold,
            color: _tp,
          ),
        ),
        content: Text(
          'No hay motorizados disponibles en este momento.\n\n¿Qué deseas hacer?',
          style: GoogleFonts.dmSans(color: _tm, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _tipoSeleccionado = TipoPedido.apartado;
                _paso = 1;
              });
            },
            child: Text(
              'APARTAR',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.bold,
                color: _pri,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
              _snack(
                'Tu carrito se mantiene guardado. Vuelve cuando hayan repartidores.',
              );
            },
            child: Text(
              'GUARDAR Y SALIR',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.bold,
                color: Colors.orange.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _enviar() async {
    if (_esDel) {
      if (_ubiCtrl.text.trim().isEmpty) {
        return _snack(
          'Sin ubicación exacta no podemos procesar el delivery. Usa GPS o solicita un APARTADO.',
          err: true,
        );
      }
      if (_celCtrl.text.trim().isEmpty) {
        return _snack(
          'Ingresa un celular de contacto para el delivery.',
          err: true,
        );
      }
    }
    if (_metodo == 'transferencia') {
      if (_comprobante == null)
        return _snack('Adjunta la captura de tu pago.', err: true);
      if (_referenciaCtrl.text.trim().isEmpty)
        return _snack('Ingresa el número de referencia.', err: true);
      if (_titularCtrl.text.trim().isEmpty)
        return _snack('Ingresa la cédula del titular.', err: true);
    }
    if (_metodo == 'efectivo') {
      if (_monto <= 0)
        return _snack('Ingresa el monto con el que vas a pagar.', err: true);
      if (_moneda == 'usd' && _monto < _totalUsd)
        return _snack(
          'El monto en divisas no cubre el total con IGTF.',
          err: true,
        );
      if (_moneda == 'bs' && _monto < _totalBs)
        return _snack('El monto en bolívares no cubre el total.', err: true);
    }
    if (_metodo == 'punto' && _esDel) {
      return _snack(
        'El pago por punto está disponible únicamente al retirar en sede.',
        err: true,
      );
    }
    setState(() => _enviando = true);
    try {
      String? url;
      if (_metodo == 'transferencia' && _comprobante != null) {
        url = await _subirCloudinary(_comprobante!);
      }
      final items = widget.itemsActivos.map((e) {
        final p = e['producto'];
        final presentacion = e['presentacion'] is Map
            ? Map<String, dynamic>.from(e['presentacion'] as Map)
            : p.presentacionPorCodigo(null);
        return ItemPedido(
          productoId: p.id,
          nombre: p.nombre,
          imagen: presentacion['imageUrl']?.toString().isNotEmpty == true
              ? presentacion['imageUrl'].toString()
              : p.imageUrl,
          cantidad: (e['cantidad'] as num).toDouble(),
          precioBs: (p.precio as num).toDouble(),
          presentacionCodigo: presentacion['codigo']?.toString(),
          presentacionNombre: presentacion['nombre']?.toString(),
          presentacionesDisponibles: p.presentacionesDisponibles,
        );
      }).toList();

      final pedido = Pedido(
        codigo: '',
        tipo: _tipoSeleccionado,
        clienteCedula: _ced,
        clienteNombre: _nom,
        clienteToken: _tok,
        clienteCelular: _celCtrl.text.trim().isNotEmpty
            ? _celCtrl.text.trim()
            : null,
        clienteDireccion: _esDel ? _dirCtrl.text : null,
        clienteUbicacion: _esDel ? _ubiCtrl.text : null,
        clienteZona: _esDel ? (_zonaSel['nombre'] ?? '') : null,
        cajaDigitalId: _caja?['caja_id'] ?? '',
        socioId: _caja?['socio_id'] ?? '',
        socioNombre: _caja?['socio_nombre'] ?? '',
        repartidorId: null,
        repartidorNombre: null,
        sede: _sed,
        items: items,
        subtotalBs: widget.totalBs,
        deliveryCostoUsd: _fleteUsd,
        costoFleteBaseUsd: _fleteBaseUsd,
        totalBultos: _bultosTotales,
        bultosGratis: _bultosGratis,
        cargoBultosUsd: _cargoBultosUsd,
        totalBs: _baseBs,
        totalUsd: _baseUsd,
        totalFinalBs: _totalBs,
        totalFinalUsd: _totalUsd,
        metodoPago: _metodo,
        montoEntregado: _metodo == 'efectivo' ? _monto : null,
        monedaEfectivo: _metodo == 'efectivo' ? _moneda : null,
        vueltoRequerido: _vuelto,
        aplicaIgtf: _metodo == 'efectivo' && _moneda == 'usd',
        totalIgtfUsd: _igtfUsd,
        urlComprobante: url ?? '',
        bancoDestino: _metodo == 'transferencia' ? _bancoDestino : null,
        referenciaPago: _metodo == 'transferencia'
            ? _referenciaCtrl.text.trim()
            : null,
        titularCedula: _metodo == 'transferencia'
            ? _titularCtrl.text.trim()
            : null,
      );

      _pedidoId = await _svc.crearPedido(pedido);
      _pedidoCodigo = pedido.codigo;
      _pedidoCodigoEntrega = pedido.codigoEntrega ?? '';
      widget.onOrdenCompletada();
      _siguientePaso();
    } catch (e) {
      debugPrint("Error al crear pedido: $e");
      _snack(_mensajeErrorEnvio(e), err: true);
    }
    setState(() => _enviando = false);
  }

  /// Traduce la excepción real a un mensaje accionable. Sin esto, cualquier
  /// fallo (permisos, sesión, red) aparecía como "error de conexión".
  String _mensajeErrorEnvio(Object e) {
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Tu sesión ya no tiene permisos. Cierra sesión y vuelve a entrar.';
        case 'unauthenticated':
          return 'Tu sesión expiró. Cierra sesión y vuelve a entrar.';
        case 'unavailable':
        case 'deadline-exceeded':
        case 'network-request-failed':
          return 'Sin conexión a internet. Revisa tu red e intenta de nuevo.';
        case 'already-exists':
          return 'Ya existe un pedido con estos datos. Revisa tu historial.';
        case 'resource-exhausted':
          return 'Hay mucho tráfico en este momento. Intenta de nuevo en unos segundos.';
      }
      return 'No se pudo enviar el pedido (${e.code}). Intenta de nuevo.';
    }
    return 'No se pudo enviar el pedido. Intenta de nuevo.';
  }

  Future<void> _reportarPago() async {
    try {
      String? url;
      if (_comprobante != null) {
        url = await _subirCloudinary(_comprobante!);
        if (url == null) {
          _snack('Error al subir comprobante. Intenta de nuevo.', err: true);
          return;
        }
      }
      await _svc.reportarPago(
        pedidoId: _pedidoId,
        urlComprobante: url ?? '',
        metodoPago: _metodo,
        montoEntregado: _metodo == 'efectivo' ? _monto : null,
        monedaEfectivo: _metodo == 'efectivo' ? _moneda : null,
        bancoDestino: _metodo == 'transferencia' ? _bancoDestino : null,
        referenciaPago: _metodo == 'transferencia'
            ? _referenciaCtrl.text.trim()
            : null,
        titularCedula: _metodo == 'transferencia'
            ? _titularCtrl.text.trim()
            : null,
      );
      _snack('Pago reportado exitosamente.');
      if (mounted) {
        await Future.delayed(const Duration(seconds: 1));
        if (mounted) {
          Navigator.pop(context);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PedidoDetalleScreen(pedidoId: _pedidoId),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error al reportar pago: $e");
      _snack('Error al reportar pago. ${_mensajeErrorEnvio(e)}', err: true);
    }
  }

  // ─── SHARED WIDGETS ─────────────────────────────────────────────

  Widget _title(String t) => Text(
    t,
    style: GoogleFonts.philosopher(
      fontSize: 26,
      fontWeight: FontWeight.bold,
      color: _tp,
    ),
  );

  Widget _sub(String t) =>
      Text(t, style: GoogleFonts.dmSans(color: _tm, fontSize: 14));

  Widget _chip({
    required IconData icon,
    required String t,
    required bool sel,
    required VoidCallback tap,
    required Color act,
  }) {
    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 5),
        decoration: BoxDecoration(
          color: sel ? act : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: sel ? act : _bd),
        ),
        child: Column(
          children: [
            Icon(icon, color: sel ? Colors.white : _tm, size: 24),
            const SizedBox(height: 5),
            Text(
              t,
              style: GoogleFonts.dmSans(
                color: sel ? Colors.white : _tm,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaMetodoPago({
    required IconData icon,
    required String titulo,
    required String detalle,
    required bool seleccionado,
    required bool habilitado,
    required VoidCallback onTap,
    String? etiqueta,
  }) {
    final color = habilitado ? _pri : _tm;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: seleccionado ? _pri.withValues(alpha: .08) : _card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: seleccionado ? _pri : _bd,
                width: seleccionado ? 1.7 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: seleccionado ? _pri : color.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    icon,
                    color: seleccionado ? Colors.white : color,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          color: _tp,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        detalle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          color: _tm,
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (etiqueta != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: .13),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      etiqueta,
                      style: GoogleFonts.dmSans(
                        color: Colors.deepOrange.shade800,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  )
                else if (seleccionado)
                  const Icon(Icons.check_circle_rounded, color: _pri),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _btn(String label, VoidCallback? tap, {bool loading = false}) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: _pri,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _pri.withOpacity(0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        icon: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.arrow_forward_rounded, size: 20),
        label: Text(
          label,
          style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
        ),
        onPressed: tap,
      ),
    );
  }

  Widget _backBtn({bool popScreen = false}) {
    return TextButton.icon(
      onPressed: popScreen
          ? () => Navigator.pop(context)
          : () => _pasoAnterior(),
      icon: const Icon(Icons.arrow_back_rounded, color: _tm, size: 18),
      label: Text(
        popScreen ? 'Volver al carrito' : 'Volver',
        style: GoogleFonts.dmSans(color: _tm),
      ),
    );
  }

  Widget _totalLine(
    String label,
    String value, {
    bool bold = false,
    String? extra,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.dmSans(
              color: bold ? _tp : _tm,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 16 : 14,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: GoogleFonts.philosopher(
                  color: _tp,
                  fontWeight: FontWeight.bold,
                  fontSize: bold ? 18 : 14,
                ),
              ),
              if (extra != null)
                Text(
                  extra,
                  style: GoogleFonts.firaCode(color: _tm, fontSize: 12),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── STEP 0: RESUMEN ────────────────────────────────────────────

  Widget _buildResumen() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _title('Resumen'),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _pri.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _esDel ? 'Delivery' : 'Apartado',
                  style: GoogleFonts.dmSans(
                    color: _pri,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _sub('Sede: $_sed'),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orange.shade300),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: Colors.orange.shade800,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Los productos se confirmarán durante la preparación. Si algún ítem no está disponible, se gestionará un reembolso.',
                    style: GoogleFonts.dmSans(
                      color: Colors.orange.shade900,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _bd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.itemsActivos.length} producto(s)',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.bold,
                    color: _tp,
                    fontSize: 15,
                  ),
                ),
                const Divider(height: 20),
                ...widget.itemsActivos.map((item) {
                  final p = item['producto'];
                  final c = item['cantidad'] as num;
                  final pr = (p.precio as num).toDouble();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.nombre ?? '',
                                style: GoogleFonts.dmSans(
                                  color: _tp,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '${c} x \$${pr.toStringAsFixed(2)}',
                                style: GoogleFonts.dmSans(
                                  color: _tm,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '\$${(c * pr).toStringAsFixed(2)}',
                          style: GoogleFonts.firaCode(
                            color: _tp,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const Divider(height: 20),
                _totalLine(
                  'Subtotal (Bs)',
                  'Bs. ${widget.totalBs.toStringAsFixed(2)}',
                ),
                if (_esDel && _fleteBaseUsd > 0)
                  _totalLine('Flete', '\$${_fleteBaseUsd.toStringAsFixed(2)}'),
                if (_esDel && _cargoBultosUsd > 0)
                  _totalLine(
                    'Bultos ($_bultosTotales)',
                    '\$${_cargoBultosUsd.toStringAsFixed(2)}',
                  ),
                const SizedBox(height: 8),
                _totalLine(
                  'TOTAL',
                  'Bs. ${_totalBs.toStringAsFixed(2)}',
                  bold: true,
                  extra: '\$${_totalUsd.toStringAsFixed(2)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          _btn('CONTINUAR', _siguientePaso),
          const SizedBox(height: 10),
          _backBtn(popScreen: true),
        ],
      ),
    );
  }

  // ─── STEP 1: CAJAS ──────────────────────────────────────────────

  Widget _buildCajas() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Seleccionar Caja'),
        const SizedBox(height: 6),
        _sub('Elige la caja que procesará tu pedido'),
        const SizedBox(height: 20),
        Expanded(
          child: _cargando
              ? const Center(child: CircularProgressIndicator())
              : _cajas.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: _pri.withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.point_of_sale_rounded,
                          size: 60,
                          color: _pri,
                        ),
                      ).animate().scale(curve: Curves.easeOutBack),
                      const SizedBox(height: 20),
                      Text(
                        'Cajas Cerradas',
                        style: GoogleFonts.philosopher(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _tp,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No hay cajas abiertas en $_sed.\nTu carrito se mantiene guardado.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.dmSans(
                          color: _tm,
                          height: 1.5,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _cajas.length,
                  itemBuilder: (ctx, i) {
                    final c = _cajas[i];
                    return GestureDetector(
                      onTap: () {
                        setState(() => _caja = c);
                        _siguientePaso();
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: _card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _bd),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: _pri.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.point_of_sale_rounded,
                                color: _pri,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Caja #${i + 1}',
                                    style: GoogleFonts.firaCode(
                                      fontWeight: FontWeight.bold,
                                      color: _tp,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    c['socio_nombre'] ?? '',
                                    style: GoogleFonts.dmSans(
                                      fontWeight: FontWeight.w600,
                                      color: _tp,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 12,
                                        color: _tm,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _fmtFecha(c['fecha_apertura']),
                                        style: GoogleFonts.dmSans(
                                          color: _tm,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.green.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          'Abierta',
                                          style: GoogleFonts.dmSans(
                                            color: Colors.green.shade700,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: _tm,
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    ).animate().fadeIn(delay: Duration(milliseconds: 80 * i));
                  },
                ),
        ),
        _backBtn(),
      ],
    );
  }

  // ─── STEP 2: TIPO ──────────────────────────────────────────────

  Widget _buildTipo() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Tipo de Pedido'),
          const SizedBox(height: 6),
          _sub('¿Cómo quieres recibir tu pedido?'),
          const SizedBox(height: 30),

          GestureDetector(
            onTap: () => _seleccionarTipo(TipoPedido.apartado),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _tipoSeleccionado == TipoPedido.apartado ? _pri : _card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _tipoSeleccionado == TipoPedido.apartado ? _pri : _bd,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: _tipoSeleccionado == TipoPedido.apartado
                          ? Colors.white.withOpacity(0.2)
                          : _pri.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.storefront_rounded,
                      color: _tipoSeleccionado == TipoPedido.apartado
                          ? Colors.white
                          : _pri,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Apartado',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: _tipoSeleccionado == TipoPedido.apartado
                                ? Colors.white
                                : _tp,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Retiras en tienda cuando esté listo',
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            color: _tipoSeleccionado == TipoPedido.apartado
                                ? Colors.white70
                                : _tm,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.check_circle_rounded,
                    color: _tipoSeleccionado == TipoPedido.apartado
                        ? Colors.white
                        : Colors.transparent,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          GestureDetector(
            onTap: () => _seleccionarTipo(TipoPedido.delivery),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _tipoSeleccionado == TipoPedido.delivery
                    ? Colors.orange.shade700
                    : _card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _tipoSeleccionado == TipoPedido.delivery
                      ? Colors.orange.shade700
                      : _bd,
                  width: 2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: _tipoSeleccionado == TipoPedido.delivery
                          ? Colors.white.withOpacity(0.2)
                          : Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.delivery_dining_rounded,
                      color: _tipoSeleccionado == TipoPedido.delivery
                          ? Colors.white
                          : Colors.orange.shade700,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Delivery',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: _tipoSeleccionado == TipoPedido.delivery
                                ? Colors.white
                                : _tp,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Te lo llevamos hasta tu puerta',
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            color: _tipoSeleccionado == TipoPedido.delivery
                                ? Colors.white70
                                : _tm,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.check_circle_rounded,
                    color: _tipoSeleccionado == TipoPedido.delivery
                        ? Colors.white
                        : Colors.transparent,
                    size: 24,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 40),
          if (_tipoSeleccionado != widget.tipo)
            _btn('CONTINUAR', _siguientePaso)
          else
            _btn('CONTINUAR', _siguientePaso),
          const SizedBox(height: 10),
          _backBtn(),
        ],
      ),
    );
  }

  // ─── STEP 3: DATOS DE ENTREGA (Delivery) ───────────────────────

  Widget _buildDatosEntrega() {
    if (_cargandoDelivery) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Verificando repartidores disponibles...',
              style: GoogleFonts.dmSans(color: _tm),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Datos de Entrega'), const SizedBox(height: 6),
          _sub('Completa los datos para tu delivery'),
          const SizedBox(height: 20),

          // Dirección
          Text(
            'Dirección de Entrega',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.bold,
              color: _tp,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _dirCtrl,
            maxLines: 2,
            style: TextStyle(color: _tp),
            decoration: InputDecoration(
              hintText: 'Dirección exacta de tu casa',
              hintStyle: TextStyle(color: Colors.grey.shade400),
              prefixIcon: Icon(
                Icons.map_outlined,
                color: Colors.orange.shade700,
              ),
              filled: true,
              fillColor: _card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // GPS Button
          SizedBox(
            width: double.infinity,
            height: 45,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent.withOpacity(0.1),
                foregroundColor: Colors.blueAccent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _buscandoGPS
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: Text(
                _buscandoGPS ? 'Buscando satélite...' : 'Usar Mi Ubicación GPS',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
              ),
              onPressed: _buscandoGPS ? null : _obtenerUbicacionGPS,
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _celCtrl,
            keyboardType: TextInputType.phone,
            style: TextStyle(color: _tp),
            decoration: InputDecoration(
              hintText: 'Celular de contacto (obligatorio para delivery)',
              hintStyle: TextStyle(color: Colors.grey.shade400),
              prefixIcon: Icon(
                Icons.phone_android_rounded,
                color: Colors.orange.shade700,
              ),
              filled: true,
              fillColor: _card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _ubiCtrl,
            style: TextStyle(color: _tp),
            decoration: InputDecoration(
              hintText: 'Enlace de Google Maps (obligatorio para delivery)',
              hintStyle: TextStyle(color: Colors.grey.shade400),
              prefixIcon: Icon(
                Icons.link_rounded,
                color: Colors.orange.shade700,
              ),
              filled: true,
              fillColor: _card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          if (_ubiCtrl.text.trim().isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Necesitamos tu ubicación exacta para procesar el delivery.',
                    style: GoogleFonts.dmSans(
                      color: _tp,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Si no puedes compartirla, puedes pedir un APARTADO y retirar en tienda.',
                    style: GoogleFonts.dmSans(
                      color: _tm,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _tipoSeleccionado = TipoPedido.apartado;
                        _paso = 2;
                      });
                      _snack(
                        'Perfecto: cambiamos a APARTADO. Elige tu forma de pago.',
                      );
                    },
                    icon: const Icon(Icons.storefront_outlined, size: 18),
                    label: Text(
                      'Solicitar APARTADO en su lugar',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          Text(
            'Zona de Delivery',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.bold,
              color: _tp,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          _selectorZonasCheckout(),
          if (_zonaId == null && _zonas.isEmpty && !_cargandoZonas) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _tipoSeleccionado = TipoPedido.apartado;
                  _paso = 2;
                });
                _snack(
                  'Cambiamos a retiro en sede. Tu caja seleccionada se conserva.',
                );
              },
              icon: const Icon(Icons.storefront_outlined),
              label: const Text('ELEGIR RETIRO EN SEDE'),
            ),
          ],
          const SizedBox(height: 20),

          // Disponibilidad operativa
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _deliveryDisponiblesEnZona > 0
                  ? Colors.green.withOpacity(0.08)
                  : Colors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _deliveryDisponiblesEnZona > 0
                    ? Colors.green.shade200
                    : Colors.orange.shade200,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _deliveryDisponiblesEnZona > 0
                      ? Icons.delivery_dining_rounded
                      : Icons.schedule_rounded,
                  color: _deliveryDisponiblesEnZona > 0
                      ? Colors.green.shade700
                      : Colors.orange.shade800,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _errorDisponibilidadDelivery
                        ? 'No pudimos comprobar la disponibilidad en este momento. Inténtalo de nuevo.'
                        : _deliveryDisponiblesEnZona > 0
                        ? '${_deliveryDisponiblesEnZona} repartidor(es) disponibles para atender tu pedido.'
                        : 'En este momento no hay repartidores disponibles para esta zona. Puedes volver más tarde.',
                    style: GoogleFonts.dmSans(
                      color: _tp,
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_zonaId != null &&
              (_deliveryDisponiblesEnZona <= 0 ||
                  _errorDisponibilidadDelivery)) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _errorDisponibilidadDelivery
                    ? _cargarDisponibilidadDelivery
                    : () {
                        setState(() {
                          _tipoSeleccionado = TipoPedido.apartado;
                          _paso = 2;
                          if (_metodo == 'punto') {
                            _metodo = 'transferencia';
                          }
                        });
                        _snack(
                          'Cambiamos a retiro en sede. Tu caja seleccionada se conserva; elige Apartado para continuar.',
                        );
                      },
                icon: const Icon(Icons.storefront_outlined),
                label: Text(
                  _errorDisponibilidadDelivery
                      ? 'VOLVER A COMPROBAR DISPONIBILIDAD'
                      : 'CAMBIAR A RETIRO EN SEDE',
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'No necesitas seleccionar un repartidor. El equipo de control asignará uno cuando tu pedido esté preparado.',
            style: GoogleFonts.dmSans(color: _tm, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 20),
          _totalLine('Flete', '\$${_fleteBaseUsd.toStringAsFixed(2)}'),
          if (_cargoBultosUsd > 0)
            _totalLine(
              'Cargo por bultos ($_bultosTotales bulto(s), $_bultosGratis gratis)',
              '\$${_cargoBultosUsd.toStringAsFixed(2)}',
            ),
          _totalLine(
            'TOTAL CON FLETE',
            'Bs. ${_totalBs.toStringAsFixed(2)}',
            bold: true,
            extra: '\$${_totalUsd.toStringAsFixed(2)}',
          ),
          const SizedBox(height: 20),

          _btn(
            (_zonaId == null ||
                    _dirCtrl.text.trim().isEmpty ||
                    _ubiCtrl.text.trim().isEmpty ||
                    _celCtrl.text.trim().isEmpty ||
                    _deliveryDisponiblesEnZona <= 0)
                ? 'COMPLETA LOS DATOS'
                : 'CONTINUAR',
            (_zonaId != null &&
                    _dirCtrl.text.trim().isNotEmpty &&
                    _ubiCtrl.text.trim().isNotEmpty &&
                    _celCtrl.text.trim().isNotEmpty &&
                    _deliveryDisponiblesEnZona > 0)
                ? _siguientePaso
                : null,
          ),
          const SizedBox(height: 10),
          _backBtn(),
        ],
      ),
    );
  }

  // ─── STEP 4: PAGO ───────────────────────────────────────────────

  Widget _buildPago() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _title('Pago'),
              Text(
                'Bs. ${_baseBs.toStringAsFixed(2)}',
                style: GoogleFonts.philosopher(
                  color: _tp,
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Método de Pago',
            style: GoogleFonts.dmSans(
              color: _tp,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 10),
          Listener(
            onPointerSignal: (signal) {
              if (signal is! PointerScrollEvent ||
                  !_metodosPagoController.hasClients) {
                return;
              }
              GestureBinding.instance.pointerSignalResolver.register(signal, (
                event,
              ) {
                if (event is! PointerScrollEvent ||
                    !_metodosPagoController.hasClients) {
                  return;
                }
                final position = _metodosPagoController.position;
                final delta = event.scrollDelta.dx != 0
                    ? event.scrollDelta.dx
                    : event.scrollDelta.dy;
                _metodosPagoController.animateTo(
                  (position.pixels + delta)
                      .clamp(position.minScrollExtent, position.maxScrollExtent)
                      .toDouble(),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                );
              });
            },
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: SizedBox(
                height: 122,
                child: PageView.builder(
                  controller: _metodosPagoController,
                  itemCount: 4,
                  onPageChanged: (index) {
                    if (index == 3) return;
                    if (index == 2 && _esDel) {
                      _metodosPagoController.animateToPage(
                        0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      );
                      return;
                    }
                    final metodo = switch (index) {
                      1 => 'efectivo',
                      2 => 'punto',
                      _ => 'transferencia',
                    };
                    if (_metodo != metodo) setState(() => _metodo = metodo);
                  },
                  itemBuilder: (context, index) => switch (index) {
                    0 => _tarjetaMetodoPago(
                      icon: Icons.account_balance_rounded,
                      titulo: 'Transferencia / Pago Móvil',
                      detalle:
                          'Paga con los datos de la caja y reporta la operación.',
                      seleccionado: _metodo == 'transferencia',
                      habilitado: true,
                      onTap: () => _seleccionarMetodoEnCarrusel(0),
                    ),
                    1 => _tarjetaMetodoPago(
                      icon: Icons.payments_rounded,
                      titulo: 'Efectivo',
                      detalle: 'Paga al retirar o al recibir tu pedido.',
                      seleccionado: _metodo == 'efectivo',
                      habilitado: true,
                      onTap: () => _seleccionarMetodoEnCarrusel(1),
                    ),
                    2 => _tarjetaMetodoPago(
                      icon: Icons.point_of_sale_rounded,
                      titulo: 'Punto en sede',
                      detalle: _esDel
                          ? 'Disponible solo para retiro en sede.'
                          : 'Paga con tarjeta cuando retires tu pedido.',
                      seleccionado: _metodo == 'punto',
                      habilitado: !_esDel,
                      onTap: () => _seleccionarMetodoEnCarrusel(2),
                    ),
                    _ => _tarjetaMetodoPago(
                      icon: Icons.shopping_bag_outlined,
                      titulo: 'Cashea',
                      detalle: 'Estamos preparando esta forma de pago.',
                      seleccionado: false,
                      habilitado: false,
                      etiqueta: 'PRÓXIMAMENTE',
                      onTap: () =>
                          _snack('Cashea estará disponible próximamente.'),
                    ),
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Desliza o usa la rueda del mouse para ver los métodos',
              style: GoogleFonts.dmSans(color: _tm, fontSize: 10),
            ),
          ),
          const SizedBox(height: 24),

          if (_metodo == 'transferencia') ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _pri.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Datos de pago de la caja',
                    style: GoogleFonts.dmSans(
                      color: _tp,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _caja?['pago_movil'] ?? 'Consulta en tienda',
                    style: GoogleFonts.dmSans(color: _pri, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Monto a transferir: Bs. ${_totalBs.toStringAsFixed(2)}',
                    style: GoogleFonts.dmSans(
                      color: _tp,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _botonCopiarDato(
                        'cédula',
                        _datoPagoMovil(['CI/RIF', 'cédula', 'cedula', 'CI']),
                      ),
                      _botonCopiarDato(
                        'celular',
                        _datoPagoMovil([
                          'Tel',
                          'Teléfono',
                          'Telefono',
                          'Celular',
                        ]),
                      ),
                      _botonCopiarDato(
                        'monto',
                        'Bs. ${_totalBs.toStringAsFixed(2)}',
                      ),
                      _botonCopiarDato(
                        'cuenta',
                        _datoPagoMovil([
                          'Cta',
                          'Cuenta',
                          'Número de cuenta',
                          'Numero de cuenta',
                        ]),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Datos de la Transferencia',
              style: GoogleFonts.dmSans(
                color: _tp,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _bancoDestino.isEmpty ? null : _bancoDestino,
              decoration: InputDecoration(
                labelText: 'Banco destino',
                filled: true,
                fillColor: _card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'Mercantil', child: Text('Mercantil')),
                DropdownMenuItem(
                  value: 'Provincial',
                  child: Text('Provincial'),
                ),
                DropdownMenuItem(value: 'Banesco', child: Text('Banesco')),
                DropdownMenuItem(
                  value: 'Banco de Venezuela',
                  child: Text('Banco de Venezuela'),
                ),
                DropdownMenuItem(value: 'Bod', child: Text('BOD')),
                DropdownMenuItem(value: 'Exterior', child: Text('Exterior')),
                DropdownMenuItem(value: 'National', child: Text('National')),
                DropdownMenuItem(value: 'Santander', child: Text('Santander')),
                DropdownMenuItem(value: 'Otros', child: Text('Otros')),
              ],
              onChanged: (v) => setState(() => _bancoDestino = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _referenciaCtrl,
              keyboardType: TextInputType.number,
              style: TextStyle(color: _tp, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'N° de Referencia',
                hintText: 'Ej: 1234567890',
                filled: true,
                fillColor: _card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.tag_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titularCtrl,
              style: TextStyle(color: _tp),
              decoration: InputDecoration(
                labelText: 'Cédula del titular',
                hintText: 'Ej: V-12345678',
                filled: true,
                fillColor: _card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Comprobante de Pago',
              style: GoogleFonts.dmSans(
                color: _tp,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            _sub('Adjunta la captura de tu transferencia'),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () async {
                try {
                  final img = await _picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 70,
                    maxWidth: 1000,
                  );
                  if (img != null) setState(() => _comprobante = img);
                } catch (_) {}
              },
              child: Container(
                width: double.infinity,
                height: 130,
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _pri.withOpacity(0.4), width: 1.5),
                ),
                child: _comprobante == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.cloud_upload_rounded,
                            color: _pri,
                            size: 36,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Toca para subir captura',
                            style: GoogleFonts.dmSans(
                              color: _pri,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: kIsWeb
                            ? Image.network(
                                _comprobante!.path,
                                fit: BoxFit.cover,
                              )
                            : Image.file(
                                File(_comprobante!.path),
                                fit: BoxFit.cover,
                              ),
                      ),
              ),
            ),
          ],

          if (_metodo == 'efectivo') ...[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.04),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '¿En qué moneda vas a pagar?',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.bold,
                      color: _tp,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _chip(
                          icon: Icons.payments_rounded,
                          t: 'Bolívares (Bs)',
                          sel: _moneda == 'bs',
                          tap: () => setState(() {
                            _moneda = 'bs';
                            _montoCtrl.clear();
                            _monto = 0;
                          }),
                          act: Colors.green.shade700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _chip(
                          icon: Icons.attach_money_rounded,
                          t: 'Divisas (\$)',
                          sel: _moneda == 'usd',
                          tap: () => setState(() {
                            _moneda = 'usd';
                            _montoCtrl.clear();
                            _monto = 0;
                          }),
                          act: Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  if (_moneda == 'usd') ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: Colors.orange.shade800,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Aplica 3% de IGTF (+ \$${_igtfUsd.toStringAsFixed(2)})',
                            style: GoogleFonts.dmSans(
                              color: Colors.orange.shade800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total a Pagar:',
                        style: GoogleFonts.dmSans(color: _tp),
                      ),
                      Text(
                        _moneda == 'usd'
                            ? '\$${_totalUsd.toStringAsFixed(2)}'
                            : 'Bs. ${_totalBs.toStringAsFixed(2)}',
                        style: GoogleFonts.philosopher(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: _tp,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _montoCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: TextStyle(color: _tp, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: '¿Con qué billete vas a pagar?',
                      prefixText: _moneda == 'usd' ? '\$ ' : 'Bs. ',
                      filled: true,
                      fillColor: _card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (v) => setState(
                      () =>
                          _monto = double.tryParse(v.replaceAll(',', '.')) ?? 0,
                    ),
                  ),
                  if (_monto > 0) ...[
                    const SizedBox(height: 14),
                    if (_monto < (_moneda == 'usd' ? _totalUsd : _totalBs))
                      Text(
                        'Monto insuficiente para cubrir el total.',
                        style: GoogleFonts.dmSans(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      )
                    else ...[
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Vuelto:',
                            style: GoogleFonts.dmSans(
                              color: _tp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            _moneda == 'usd'
                                ? '\$${_vuelto.toStringAsFixed(2)}'
                                : 'Bs. ${_vuelto.toStringAsFixed(2)}',
                            style: GoogleFonts.firaCode(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: Colors.green.shade600,
                            ),
                          ),
                        ],
                      ),
                      if (_moneda == 'usd' && _vuelto > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Vuelto en Bs: Bs. ${(_vuelto * _tasa).toStringAsFixed(2)} a la tasa del día.',
                            style: GoogleFonts.dmSans(color: _tm, fontSize: 11),
                          ),
                        ),
                    ],
                  ],
                ],
              ),
            ),
          ],
          if (_metodo == 'punto') ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _pri.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _pri.withValues(alpha: .2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pago al retirar en sede',
                    style: GoogleFonts.dmSans(
                      color: _tp,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pagarás con tarjeta en el punto de venta cuando retires tu pedido en $_sed. No realices ningún pago por adelantado.',
                    style: GoogleFonts.dmSans(
                      color: _tm,
                      height: 1.45,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Total: Bs. ${_totalBs.toStringAsFixed(2)} · \$${_totalUsd.toStringAsFixed(2)}',
                    style: GoogleFonts.dmSans(
                      color: _tp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 30),
          _btn(
            _enviando
                ? 'PROCESANDO...'
                : (_metodo == 'transferencia'
                      ? 'ENVIAR Y REPORTAR PAGO'
                      : _metodo == 'punto'
                      ? 'SOLICITAR PEDIDO PARA RETIRO'
                      : 'ENVIAR ORDEN'),
            _enviando ? null : _enviar,
            loading: _enviando,
          ),
          const SizedBox(height: 10),
          _backBtn(),
        ],
      ),
    );
  }

  // ─── STEP 5: CONFIRMACIÓN ───────────────────────────────────────

  Widget _buildConfirmacion() {
    final qrData = _pedidoCodigo;
    final codigoEntrega = _pedidoCodigoEntrega;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          const Icon(
            Icons.cloud_done_rounded,
            color: _pri,
            size: 70,
          ).animate().scale().shimmer(),
          const SizedBox(height: 16),
          Text(
            '¡Orden Enviada!',
            style: GoogleFonts.philosopher(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: _tp,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _esDel
                ? 'Tu pedido fue enviado. Te notificaremos cuando el repartidor lo tome.'
                : 'Tu pedido fue enviado. El cajero preparará tu mercancía para retiro.',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(color: _tm, fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _pri.withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Text(
                  _pedidoCodigo,
                  style: GoogleFonts.firaCode(
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                    color: _tp,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Código de tu orden',
                  style: GoogleFonts.dmSans(color: _tm, fontSize: 12),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _bd),
                  ),
                  child: QrImageView(
                    data: qrData,
                    version: QrVersions.auto,
                    size: 150,
                    dataModuleStyle: const QrDataModuleStyle(
                      color: Colors.black87,
                      dataModuleShape: QrDataModuleShape.circle,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _pri,
                    side: BorderSide(color: _pri.withOpacity(0.4)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    try {
                      final qr = QrPainter.withQr(
                        qr: QrValidator.validate(
                          data: qrData,
                          version: QrVersions.auto,
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                        ).qrCode!,
                        color: Colors.black87,
                        emptyColor: Colors.white,
                        gapless: true,
                      );
                      final dir = await getApplicationDocumentsDirectory();
                      final file = File('${dir.path}/QR_$_pedidoCodigo.png');
                      final img = await qr.toImageData(
                        512,
                        format: ui.ImageByteFormat.png,
                      );
                      if (img != null) {
                        await file.writeAsBytes(img.buffer.asUint8List());
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'QR guardado en: ${file.path}',
                                style: GoogleFonts.dmSans(),
                              ),
                              backgroundColor: _pri,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(
                    'Guardar QR',
                    style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

          if (codigoEntrega.isNotEmpty) ...[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orange.shade300, width: 2),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.vpn_key_rounded,
                    color: Colors.orange.shade700,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Código de Entrega',
                    style: GoogleFonts.dmSans(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Comparte este código con el repartidor al entregar',
                    style: GoogleFonts.dmSans(color: _tm, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    codigoEntrega,
                    style: GoogleFonts.firaCode(
                      color: Colors.orange.shade700,
                      fontSize: 48,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _pri,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.payment_rounded, size: 20),
              label: Text(
                'YA REALICÉ EL PAGO',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
              ),
              onPressed: () async {
                await _reportarPago();
                if (mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _tp,
                side: BorderSide(color: _bd),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.receipt_long_rounded, size: 20),
              label: Text(
                'VER MI PEDIDO',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
              ),
              onPressed: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PedidoDetalleScreen(pedidoId: _pedidoId),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            icon: const Icon(Icons.store_rounded, color: _tm, size: 18),
            label: Text(
              'VOLVER A LA TIENDA',
              style: GoogleFonts.dmSans(color: _tm),
            ),
          ),
        ],
      ),
    );
  }

  // ─── BUILD ──────────────────────────────────────────────────────

  Widget _buildPasoActual() {
    switch (_paso) {
      case 0:
        return _buildResumen();
      case 1:
        return _buildCajas();
      case 2:
        return _buildTipo();
      case 3:
        return _buildDatosEntrega();
      case 4:
        return _buildPago();
      case 5:
        return _buildConfirmacion();
      default:
        return _buildResumen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0.05, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                    ),
                child: child,
              ),
            ),
            child: _buildPasoActual(),
          ),
        ),
      ),
    );
  }
}
