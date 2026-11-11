import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../helpers/imagen_helper.dart';
import '../../models/pedido.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';

class VerificarPagoScreen extends StatefulWidget {
  final Pedido pedido;
  const VerificarPagoScreen({super.key, required this.pedido});

  @override
  State<VerificarPagoScreen> createState() => _VerificarPagoScreenState();
}

class _VerificarPagoScreenState extends State<VerificarPagoScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _primary = Color(0xFF2E7D32);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);

  final PedidoService _service = PedidoService();
  String _socioId = '';
  String _socioNombre = 'Socio';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final session = SessionService();
    if (!mounted) return;
    setState(() {
      _socioId = session.socioId;
      _socioNombre = session.socioNombre.isNotEmpty ? session.socioNombre : 'Socio';
    });
  }

  String _fmt(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} '
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  String _cleanError(Object e) {
    final raw = e.toString();
    debugPrint('[VerificarPago] ERROR RAW: $raw');
    if (raw.contains('Dart exception thrown from converted Future')) {
      return 'Error de conexión con el servidor. Intenta de nuevo.';
    }
    if (raw.contains('failed-precondition')) {
      return 'El pedido cambió de estado. Recarga e intenta de nuevo.';
    }
    if (raw.contains('permission-denied')) {
      return 'Sin permisos para esta operación.';
    }
    if (raw.contains('unavailable') || raw.contains('deadline-exceeded')) {
      return 'Sin conexión. Verifica tu red e intenta de nuevo.';
    }
    return raw.replaceFirst('Exception: ', '');
  }

  Future<void> _aprobar() async {
    if (_busy) return;
    if (_socioId.isEmpty) {
      _snack('No se encontró la sesión del socio.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.verificarPago(
        pedidoId: widget.pedido.id!,
        aprobado: true,
        socioId: _socioId,
        socioNombre: _socioNombre,
      );
      if (!mounted) return;
      _snack('Pago confirmado. El pedido pasó a preparación.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('No se pudo aprobar: ${_cleanError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rechazar(String motivo) async {
    if (_busy) return;
    if (_socioId.isEmpty) {
      _snack('No se encontró la sesión del socio.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.verificarPago(
        pedidoId: widget.pedido.id!,
        aprobado: false,
        socioId: _socioId,
        socioNombre: _socioNombre,
        motivoRechazo: motivo,
      );
      if (!mounted) return;
      _snack('Pago rechazado. El cliente podrá reportarlo nuevamente.', error: true);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('No se pudo rechazar: ${_cleanError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _dialogoRechazo() {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Rechazar pago',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Motivo del rechazo...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              _rechazar(controller.text.trim());
            },
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
  }

  void _dialogoCancelar() {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Cancelar pedido',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '¿Cancelar esta orden? Úsalo para pedidos duplicados o enviados por error.',
              style: GoogleFonts.dmSans(color: _muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 2,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Motivo (ej: pedido duplicado)...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(dialogContext);
              _cancelar(controller.text.trim());
            },
            child: const Text('Cancelar pedido'),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelar(String motivo) async {
    if (_busy) return;
    if (_socioId.isEmpty) {
      _snack('No se encontró la sesión del socio.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.cancelarPedido(
        pedidoId: widget.pedido.id!,
        motivo: motivo.isEmpty ? 'Cancelado por el socio' : motivo,
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
      );
      if (!mounted) return;
      _snack('Pedido cancelado.', error: true);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('No se pudo cancelar: ${_cleanError(e)}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.redAccent : _primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _box(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _border),
        ),
        child: child,
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(label, style: GoogleFonts.dmSans(color: _muted)),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: GoogleFonts.dmSans(
                  color: _text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.pedido;
    final transferencia = p.metodoPago == 'transferencia';
    final efectivo = p.metodoPago == 'efectivo';
    final punto = p.metodoPago == 'punto';

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        title: Text(
          'Verificar pago',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                p.codigo,
                style: GoogleFonts.firaCode(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _box(
              Column(
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Color(0x142E7D32),
                        child: Icon(Icons.person, color: _primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.clienteNombre,
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.w700,
                                color: _text,
                              ),
                            ),
                            Text(
                              'C.I. ${p.clienteCedula}',
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: _muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 26),
                  _row('Método', p.nombreMetodoPago),
                  _row('Total Bs.', 'Bs. ${p.totalFinalBs.toStringAsFixed(2)}'),
                  _row('Total USD', '\$${p.totalFinalUsd.toStringAsFixed(2)}'),
                ],
              ),
            ),
            if (transferencia)
              _box(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Comprobante',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w700,
                        color: _text,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (p.urlComprobante.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: CachedNetworkImage(
                          imageUrl: urlImagenOptimizada(p.urlComprobante),
                          width: double.infinity,
                          height: 300,
                          fit: BoxFit.contain,
                          placeholder: (_, __) => const SizedBox(
                            height: 300,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          errorWidget: (_, __, ___) => const SizedBox(
                            height: 160,
                            child: Center(
                              child: Icon(Icons.broken_image_outlined, size: 48),
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(
                        height: 120,
                        child: Center(child: Text('No hay comprobante adjunto.')),
                      ),
                  ],
                ),
              )
            else if (efectivo)
              _box(
                Column(
                  children: [
                    _row('Moneda', p.monedaEfectivo ?? 'No indicada'),
                    _row(
                      'Monto entregado',
                      '\$${(p.montoEntregado ?? 0).toStringAsFixed(2)}',
                    ),
                    _row(
                      'Vuelto',
                      '\$${p.vueltoRequerido.toStringAsFixed(2)}',
                    ),
                  ],
                ),
              ),
            if (punto)
              _box(
                Text(
                  'Confirma el pago únicamente después de cobrar con tarjeta en el punto de venta de la sede.',
                  style: GoogleFonts.dmSans(
                    color: _text,
                    height: 1.45,
                    fontSize: 13,
                  ),
                ),
              ),
            _box(
              Column(
                children: [
                  _row('Sede', p.sede),
                  _row('Creado', _fmt(p.fechaCreacion)),
                  _row('Actualizado', _fmt(p.fechaActualizacion)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _aprobar,
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: const Text('CONFIRMAR PAGO'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _dialogoRechazo,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('RECHAZAR'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _dialogoCancelar,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.remove_circle_outline),
                label: const Text('CANCELAR PEDIDO'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
