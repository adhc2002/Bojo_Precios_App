import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../constants/pedido_estados.dart';
import '../../models/pedido.dart';
import '../../models/producto.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';

class VerificarCodigoScreen extends StatefulWidget {
  const VerificarCodigoScreen({super.key});

  @override
  State<VerificarCodigoScreen> createState() => _VerificarCodigoScreenState();
}

class _VerificarCodigoScreenState extends State<VerificarCodigoScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);
  static const _primary = Color(0xFF2E7D32);

  final PedidoService _service = PedidoService();
  final _codeCtrl = TextEditingController();
  final MobileScannerController _cameraController = MobileScannerController(
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  String _socioId = '';
  String _socioNombre = 'Socio';
  bool _busy = false;
  bool _scanning = true;
  bool _showManual = false;
  Pedido? _pedidoEncontrado;
  String? _error;

  @override
  void initState() {
    super.initState();
    final session = SessionService();
    _socioId = session.socioId;
    _socioNombre = session.socioNombre.isNotEmpty ? session.socioNombre : 'Socio';
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _cameraController.dispose();
    super.dispose();
  }

  // ─── QR DETECTION ───────────────────────────────────────────────

  void _onBarcodeDetected(BarcodeCapture capture) {
    if (!_scanning || _busy) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode == null || barcode.rawValue == null) return;

    final raw = barcode.rawValue!.trim();
    HapticFeedback.mediumImpact();
    _scanning = false;
    _buscarPedido(raw);
  }

  // ─── BUSCAR PEDIDO ─────────────────────────────────────────────

  Future<void> _buscarPedido(String codigo) async {
    setState(() {
      _busy = true;
      _error = null;
      _pedidoEncontrado = null;
    });

    try {
      final normalized = _normalizeCodigo(codigo);

      final snap = await FirebaseFirestore.instance
          .collection('pedidos')
          .where('codigo', isEqualTo: normalized)
          .limit(1)
          .get();

      if (snap.docs.isEmpty) {
        setState(() {
          _error = 'No se encontró ningún pedido con el código: $normalized';
          _busy = false;
        });
        return;
      }

      final doc = snap.docs.first;
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] = doc.id;
      final pedido = Pedido.fromMap(data);

      setState(() {
        _pedidoEncontrado = pedido;
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error al buscar: $e';
        _busy = false;
      });
    }
  }

  String _normalizeCodigo(String input) {
    var code = input.trim().toUpperCase();
    // Si el QR contiene datos compuestos (ORDEN|id|cedula|tipo), extraer solo el código
    if (code.contains('|')) {
      final parts = code.split('|');
      for (final p in parts) {
        if (p.startsWith('MB-')) {
          code = p;
          break;
        }
      }
    }
    return code;
  }

  // ─── VERIFICAR CÓDIGO DE RETIRO ────────────────────────────────

  void _verificarCodigoRetiro() {
    if (_pedidoEncontrado == null) return;

    final pedido = _pedidoEncontrado!;
    final codigoRetiro = pedido.codigoRetiro;

    if (codigoRetiro == null || codigoRetiro.isEmpty) {
      _snack('Este pedido no tiene código de retiro asignado.', error: true);
      return;
    }

    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        child: Container(
          padding: const EdgeInsets.all(28),
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.pin_rounded, color: _primary, size: 26),
              ),
              const SizedBox(height: 16),
              Text(
                'Verificar Retiro',
                style: GoogleFonts.philosopher(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Ingresa el código de 4 dígitos que\nel cliente presenta',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  color: _muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: GoogleFonts.firaCode(
                  fontSize: 24,
                  color: _text,
                  letterSpacing: 8,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '••••',
                  hintStyle: GoogleFonts.firaCode(
                    color: Colors.grey.shade400,
                    letterSpacing: 8,
                  ),
                  filled: true,
                  fillColor: _bg,
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: _primary, width: 1.5),
                  ),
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
                          color: _bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'CANCELAR',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: _muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final input = ctrl.text.trim();
                        Navigator.pop(ctx);
                        _validarCodigoRetiro(input, codigoRetiro);
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: _primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'VERIFICAR',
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
    );
  }

  Future<void> _validarCodigoRetiro(String input, String codigoCorrecto) async {
    if (input.isEmpty) {
      _snack('Ingresa el código de retiro.', error: true);
      return;
    }

    if (input != codigoCorrecto) {
      _snack('Código incorrecto. El cliente debe mostrar el código correcto.', error: true);
      return;
    }

    // Código correcto → entregar pedido
    setState(() => _busy = true);
    try {
      await _service.actualizarEstado(
        pedidoId: _pedidoEncontrado!.id!,
        nuevoEstado: PedidoEstado.entregado,
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
        observaciones: 'Código de retiro verificado. Pedido entregado.',
      );

      if (!mounted) return;
      _snack('Pedido entregado exitosamente.');
      setState(() {
        _pedidoEncontrado = null;
        _scanning = true;
        _codeCtrl.clear();
      });
    } catch (e) {
      if (mounted) _snack('Error al entregar: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ─── VERIFICAR CÓDIGO Y ENTREGAR A DOMICILIO ─────────────────

  void _verificarCodigoDelivery() {
    if (_pedidoEncontrado == null) return;

    final pedido = _pedidoEncontrado!;
    final codigoEntrega = pedido.codigoEntrega;

    if (codigoEntrega == null || codigoEntrega.isEmpty) {
      _snack('Este pedido no tiene código de entrega asignado.', error: true);
      return;
    }

    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        child: Container(
          padding: const EdgeInsets.all(28),
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.local_shipping_rounded, color: Colors.orange.shade700, size: 26),
              ),
              const SizedBox(height: 16),
              Text(
                'Verificar Delivery',
                style: GoogleFonts.philosopher(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pide al cliente el código de seguridad\npara confirmar la entrega',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  color: _muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: GoogleFonts.firaCode(
                  fontSize: 24,
                  color: _text,
                  letterSpacing: 8,
                ),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  hintText: '••••',
                  hintStyle: GoogleFonts.firaCode(
                    color: Colors.grey.shade400,
                    letterSpacing: 8,
                  ),
                  filled: true,
                  fillColor: _bg,
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: _primary, width: 1.5),
                  ),
                ),
                onSubmitted: (_) {
                  final input = ctrl.text.trim();
                  Navigator.pop(ctx);
                  _validarCodigoDelivery(input, codigoEntrega);
                },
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
                          color: _bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'CANCELAR',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: _muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final input = ctrl.text.trim();
                        Navigator.pop(ctx);
                        _validarCodigoDelivery(input, codigoEntrega);
                      },
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.orange.shade700,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'ENTREGAR',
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
    );
  }

  Future<void> _validarCodigoDelivery(String input, String codigoCorrecto) async {
    if (input.isEmpty) {
      _snack('Ingresa el código de seguridad.', error: true);
      return;
    }

    if (input != codigoCorrecto) {
      _snack('Código incorrecto. El cliente debe mostrar el código correcto.', error: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await _service.actualizarEstado(
        pedidoId: _pedidoEncontrado!.id!,
        nuevoEstado: PedidoEstado.entregado,
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
        observaciones: 'Código de seguridad verificado. Entrega en domicilio confirmada.',
      );

      if (!mounted) return;
      _snack('Pedido entregado exitosamente.');
      setState(() {
        _pedidoEncontrado = null;
        _scanning = true;
        _codeCtrl.clear();
      });
    } catch (e) {
      if (mounted) _snack('Error al entregar: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ─── HELPERS ───────────────────────────────────────────────────

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.dmSans(fontWeight: FontWeight.bold)),
        backgroundColor: error ? Colors.redAccent : _primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  String _fmt(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} '
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  Color _statusColor(PedidoEstado estado) {
    switch (estado) {
      case PedidoEstado.pagoPendiente:
      case PedidoEstado.pagoEnVerificacion:
        return Colors.orange;
      case PedidoEstado.pagoConfirmado:
      case PedidoEstado.preparando:
        return Colors.blue;
      case PedidoEstado.preparado:
        return Colors.teal;
      case PedidoEstado.procesadoEnCaja:
      case PedidoEstado.listoParaRetiro:
        return Colors.green;
      case PedidoEstado.asignadoADelivery:
        return Colors.indigo;
      case PedidoEstado.enRuta:
        return Colors.deepPurple;
      case PedidoEstado.entregado:
      case PedidoEstado.finalizado:
        return Colors.grey;
      case PedidoEstado.cancelado:
      case PedidoEstado.pagoRechazado:
        return Colors.red;
      default:
        return _muted;
    }
  }

  // ─── BUILD ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _text,
        elevation: 0,
        title: Text(
          'Verificar Pedido',
          style: GoogleFonts.philosopher(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        actions: [
          // Toggle cámara / manual
          IconButton(
            onPressed: () => setState(() {
              _showManual = !_showManual;
              _scanning = !_showManual;
            }),
            icon: Icon(
              _showManual ? Icons.qr_code_scanner_rounded : Icons.keyboard_rounded,
              color: _primary,
            ),
            tooltip: _showManual ? 'Escanear QR' : 'Código manual',
          ),
        ],
      ),
      body: _pedidoEncontrado != null ? _buildResultado() : _buildScanner(),
    );
  }

  Widget _buildScanner() {
    return Column(
      children: [
        // Instrucción
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.qr_code_scanner_rounded, color: _primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _showManual ? 'Ingresa el código manualmente' : 'Escanea el QR del cliente',
                      style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, color: _text, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _showManual
                          ? 'Formato: MB-YYMMDD-XXXX'
                          : 'Apunta la cámara al código del recibo',
                      style: GoogleFonts.dmSans(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (_showManual) ...[
          // Entrada manual
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  style: GoogleFonts.firaCode(fontSize: 18, color: _text, letterSpacing: 2),
                  decoration: InputDecoration(
                    hintText: 'MB-YYMMDD-XXXX',
                    hintStyle: GoogleFonts.firaCode(color: Colors.grey.shade400),
                    filled: true,
                    fillColor: _card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: _border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: _primary, width: 2),
                    ),
                    suffixIcon: IconButton(
                      onPressed: () {
                        _codeCtrl.clear();
                        setState(() => _error = null);
                      },
                      icon: Icon(Icons.clear_rounded, color: _muted, size: 20),
                    ),
                  ),
                  onSubmitted: (v) {
                    if (v.trim().isNotEmpty) _buscarPedido(v.trim());
                  },
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _busy || _codeCtrl.text.trim().isEmpty
                        ? null
                        : () => _buscarPedido(_codeCtrl.text.trim()),
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.search_rounded),
                    label: Text(
                      _busy ? 'BUSCANDO...' : 'BUSCAR PEDIDO',
                      style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          // Cámara QR
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _border),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  MobileScanner(
                    controller: _cameraController,
                    onDetect: _onBarcodeDetected,
                  ),
                  // Overlay con recuadro guía
                  Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      border: Border.all(color: _primary.withOpacity(0.6), width: 2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  Positioned(
                    bottom: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Escanea el código QR',
                        style: GoogleFonts.dmSans(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        // Error
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: GoogleFonts.dmSans(color: Colors.redAccent, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildResultado() {
    final p = _pedidoEncontrado!;
    final estado = p.estado;
    final color = _statusColor(estado);
    final esRetiro = !p.esDelivery;
    final estadoListo = estado == PedidoEstado.listoParaRetiro ||
        estado == PedidoEstado.procesadoEnCaja ||
        estado == PedidoEstado.asignadoADelivery ||
        estado == PedidoEstado.llegoAlDestino;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Header resultado
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.receipt_long_rounded,
                        color: _primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.codigo,
                            style: GoogleFonts.firaCode(
                              fontWeight: FontWeight.w700,
                              color: _text,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            p.clienteNombre,
                            style: GoogleFonts.dmSans(fontSize: 12, color: _muted),
                          ),
                          if (p.clienteCedula.isNotEmpty)
                            Text(
                              'C.I. ${p.clienteCedula}',
                              style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
                            ),
                          if ((p.clienteCelular ?? '').isNotEmpty)
                            Text(
                              'Cel: ${p.clienteCelular}',
                              style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        p.nombreEstado,
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 26),
                _row('Tipo', p.esDelivery ? 'Delivery' : 'Retiro en tienda'),
                _row('Sede', p.sede),
                _row('Productos', '${p.productosSolicitados}'),
                _row('Total', 'Bs. ${p.totalFinalBs.toStringAsFixed(2)}'),
                _row('Pago', p.metodoPago == 'transferencia' ? 'Transferencia' : 'Efectivo'),
                if (p.codigoRetiro != null && p.codigoRetiro!.isNotEmpty)
                  _row('Cód. Retiro', p.codigoRetiro!),
                if (p.esDelivery && p.clienteDireccion != null)
                  _row('Dirección', p.clienteDireccion!),
                _row('Creado', _fmt(p.fechaCreacion)),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Items
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Productos (${p.items.length})',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, color: _text),
                ),
                const SizedBox(height: 10),
                ...p.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.nombre,
                            style: GoogleFonts.dmSans(color: _text, fontSize: 13),
                          ),
                        ),
                        Text(
                          'x${formatearCantidad(item.cantidad)}',
                          style: GoogleFonts.dmSans(color: _muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Botones de acción
          if (estadoListo && esRetiro) ...[
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: _busy ? null : _verificarCodigoRetiro,
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.pin_rounded),
                label: Text(
                  'VERIFICAR CÓDIGO Y ENTREGAR',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ] else if (estadoListo && p.esDelivery) ...[
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: _busy ? null : _verificarCodigoDelivery,
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.local_shipping_rounded),
                label: Text(
                  'VERIFICAR CÓDIGO Y ENTREGAR',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: Colors.orange.shade800, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Este pedido está en estado "${p.nombreEstado}".\nNo se puede entregar hasta que esté listo.',
                      style: GoogleFonts.dmSans(color: Colors.orange.shade900, fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),

          // Volver a escanear
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: () => setState(() {
                _pedidoEncontrado = null;
                _scanning = true;
                _error = null;
                _codeCtrl.clear();
              }),
              style: OutlinedButton.styleFrom(
                foregroundColor: _text,
                side: BorderSide(color: _border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
              label: Text(
                'ESCANEAR OTRO',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: GoogleFonts.dmSans(color: _muted, fontSize: 13))),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: GoogleFonts.dmSans(color: _text, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ],
        ),
      );
}
