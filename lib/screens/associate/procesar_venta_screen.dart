import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../helpers/imagen_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/pedido.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';

class ProcesarVentaScreen extends StatefulWidget {
  final Pedido pedido;
  const ProcesarVentaScreen({super.key, required this.pedido});

  @override
  State<ProcesarVentaScreen> createState() => _ProcesarVentaScreenState();
}

class _ProcesarVentaScreenState extends State<ProcesarVentaScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);
  static const _primary = Color(0xFF2E7D32);
  static const _accent = Color(0xFF8B5CF6);

  final _service = PedidoService();
  final _facturaCtrl = TextEditingController();
  final _cajaCtrl = TextEditingController();
  final _picker = ImagePicker();
  String _socioId = '';
  String _socioNombre = 'Socio';
  String? _fotoFactura;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  @override
  void dispose() {
    _facturaCtrl.dispose();
    _cajaCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final session = SessionService();
    if (!mounted) return;
    setState(() {
      _socioId = session.socioId;
      _socioNombre = session.socioNombre.isNotEmpty
          ? session.socioNombre
          : 'Socio';
    });
  }

  Future<void> _foto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1200,
    );
    if (file == null) return;
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/dts6ffc64/image/upload'),
      );
      request.fields['upload_preset'] = 'bojo_productos';
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          await file.readAsBytes(),
          filename: file.name,
        ),
      );
      final response = await request.send();
      if (response.statusCode != 200)
        throw Exception('Cloudinary respondió ${response.statusCode}');
      final body =
          jsonDecode(String.fromCharCodes(await response.stream.toBytes()))
              as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _fotoFactura = body['secure_url']?.toString());
    } catch (e) {
      if (mounted) _snack('No se pudo subir la foto: $e', error: true);
    }
  }

  Future<void> _confirmar() async {
    final numero = _facturaCtrl.text.trim();
    if (numero.isEmpty) {
      _snack('Ingresa el número de factura.', error: true);
      return;
    }
    if (_socioId.isEmpty) {
      _snack('No se encontró la sesión del socio.', error: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await _service.registrarFactura(
        pedidoId: widget.pedido.id!,
        numeroFactura: numero,
        cajaFisicaId: _cajaCtrl.text.trim().isEmpty
            ? null
            : _cajaCtrl.text.trim(),
        facturaFoto: _fotoFactura,
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
      );

      if (widget.pedido.esDelivery) {
        await _service.prepararDeliveryParaAsignacion(
          pedidoId: widget.pedido.id!,
          usuarioId: _socioId,
          usuarioNombre: _socioNombre,
        );
        await _ofrecerAsignacionDelivery();
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }

      await _service.marcarListo(
        pedidoId: widget.pedido.id!,
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
        tipo: widget.pedido.tipo,
      );

      if (!mounted) return;
      _snack('Pedido procesado y listo para retiro.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('No se pudo procesar: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ofrecerAsignacionDelivery() async {
    final deliveries = await _service.obtenerDeliveriesDisponibles(
      sede: widget.pedido.sede,
      zona: widget.pedido.clienteZona,
    );
    if (!mounted) return;

    if (deliveries.isEmpty) {
      _snack(
        'No hay Delivery disponible ahora. El pedido quedó pendiente de asignación.',
        error: true,
      );
      return;
    }

    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Asignar Delivery',
                style: GoogleFonts.dmSans(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: _text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.pedido.codigo} · ${widget.pedido.clienteZona ?? 'Zona no indicada'}',
                style: GoogleFonts.dmSans(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 14),
              ...deliveries.map(
                (d) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: _border),
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE8F5E9),
                      child: Icon(
                        Icons.delivery_dining_rounded,
                        color: _primary,
                      ),
                    ),
                    title: Text(
                      d['nombre']?.toString() ?? 'Delivery',
                      style: GoogleFonts.dmSans(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      [
                        d['vehiculo']?.toString() ?? '',
                        d['placa']?.toString() ?? '',
                      ].where((e) => e.isNotEmpty).join(' · '),
                      style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(ctx, d),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Asignar más tarde'),
              ),
            ],
          ),
        ),
      ),
    );

    if (selected == null || !mounted) return;
    try {
      await _service.asignarDelivery(
        pedidoId: widget.pedido.id!,
        deliveryId: selected['id'].toString(),
        deliveryNombre: selected['nombre']?.toString() ?? 'Delivery',
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
      );
      if (!mounted) return;
      _snack('Delivery asignado correctamente. Se envió la notificación.');
    } catch (e) {
      if (mounted) {
        _snack(
          'No se pudo asignar Delivery: ${e.toString().replaceFirst('Exception: ', '')}',
          error: true,
        );
      }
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

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? type,
  }) => TextField(
    controller: controller,
    keyboardType: type,
    style: GoogleFonts.dmSans(color: _text),
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _primary, width: 2),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final total = widget.pedido.totalFinalBs - widget.pedido.totalReembolso;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _text,
        elevation: 0,
        title: Text(
          'Procesar venta',
          style: GoogleFonts.philosopher(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _accent.withOpacity(.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      color: _accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.pedido.codigo,
                          style: GoogleFonts.firaCode(
                            fontWeight: FontWeight.w700,
                            color: _text,
                          ),
                        ),
                        Text(
                          widget.pedido.clienteNombre,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: _muted,
                          ),
                        ),
                        if (widget.pedido.clienteCedula.isNotEmpty)
                          Text(
                            'C.I. ${widget.pedido.clienteCedula}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11,
                              color: _muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Resumen',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: _text,
              ),
            ),
            const SizedBox(height: 8),
            _summary('Productos', '${widget.pedido.productosSolicitados}'),
            _summary(
              'Faltantes',
              '${widget.pedido.productosFaltantes}',
              color: widget.pedido.tieneFaltantes
                  ? Colors.orange.shade700
                  : null,
            ),
            _summary(
              'Reembolso',
              'Bs. ${widget.pedido.totalReembolso.toStringAsFixed(2)}',
              color: widget.pedido.totalReembolso > 0
                  ? Colors.red.shade700
                  : null,
            ),
            const Divider(height: 24),
            _summary(
              'TOTAL A PROCESAR',
              'Bs. ${total.toStringAsFixed(2)}',
              bold: true,
            ),
            const SizedBox(height: 20),
            _buildVerificacionDiferencias(),
            const SizedBox(height: 12),
            Text(
              'Datos de factura',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: _text,
              ),
            ),
            const SizedBox(height: 10),
            _field(_facturaCtrl, 'N.º de factura', type: TextInputType.number),
            const SizedBox(height: 10),
            _field(_cajaCtrl, 'Caja física (opcional)'),
            const SizedBox(height: 20),
            Text(
              'Foto de factura',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: _text,
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _foto,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: double.infinity,
                height: 170,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _fotoFactura != null ? _primary : _border,
                    width: _fotoFactura != null ? 2 : 1,
                  ),
                ),
                child: _fotoFactura == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.camera_alt_outlined,
                            size: 40,
                            color: _muted,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tomar foto de factura',
                            style: GoogleFonts.dmSans(color: _muted),
                          ),
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(
                            urlImagenOptimizada(_fotoFactura!),
                            fit: BoxFit.cover),
                      ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: FilledButton.icon(
                onPressed: _busy ? null : _confirmar,
                style: FilledButton.styleFrom(
                  backgroundColor: _primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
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
                label: Text(
                  _busy ? 'PROCESANDO…' : 'CONFIRMAR Y LISTO',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(
    String label,
    String value, {
    bool bold = false,
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.dmSans(
            color: bold ? _text : _muted,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.firaCode(
            color: color ?? (bold ? _text : _muted),
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  Widget _buildVerificacionDiferencias() =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('pedidos')
            .doc(widget.pedido.id)
            .snapshots(),
        builder: (context, snapshot) {
          final raw = snapshot.data?.data();
          final rawItems = raw?['items'];
          final rawReplies = raw?['respuestas_incidencias'];
          if (rawItems is! List || rawReplies is! Map)
            return const SizedBox.shrink();
          final children = <Widget>[];
          for (var index = 0; index < rawItems.length; index++) {
            final item = rawItems[index];
            final reply = rawReplies['item_$index'];
            if (item is! Map ||
                reply is! Map ||
                reply['accion'] != 'aceptar_sustitucion' ||
                ((reply['diferencia_total_bs'] ?? 0) as num).toDouble() <= 0) {
              continue;
            }
            final url = reply['comprobante_diferencia_url']?.toString();
            final status =
                reply['pago_diferencia_estado']?.toString() ??
                'sin_comprobante';
            children.add(
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item['nombre'] ?? 'Producto'} · diferencia Bs. ${((reply['diferencia_total_bs'] ?? 0) as num).toStringAsFixed(2)}',
                      style: GoogleFonts.dmSans(
                        color: _text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (url != null && url.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          urlImagenOptimizada(url),
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    Text(
                      status == 'verificado'
                          ? 'Transferencia verificada'
                          : status == 'rechazado'
                          ? 'Comprobante rechazado'
                          : url == null
                          ? 'Esperando comprobante del cliente'
                          : 'Comprobante pendiente de revisión',
                      style: GoogleFonts.dmSans(fontSize: 12, color: _muted),
                    ),
                    if (url != null && url.isNotEmpty && status != 'verificado')
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => _verificarDiferencia(index, false),
                            child: const Text('Rechazar'),
                          ),
                          FilledButton(
                            onPressed: () => _verificarDiferencia(index, true),
                            child: const Text('Verificar transferencia'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }
          if (children.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Diferencias por sustituciones',
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: _text,
                ),
              ),
              const SizedBox(height: 8),
              ...children,
            ],
          );
        },
      );

  Future<void> _verificarDiferencia(int itemIndex, bool aprobado) async {
    try {
      await _service.verificarComprobanteDiferencia(
        pedidoId: widget.pedido.id!,
        itemIndex: itemIndex,
        aprobado: aprobado,
        socioId: _socioId,
      );
      if (mounted)
        _snack(
          aprobado ? 'Diferencia verificada.' : 'Comprobante rechazado.',
          error: !aprobado,
        );
    } catch (e) {
      if (mounted)
        _snack('No se pudo actualizar el comprobante: $e', error: true);
    }
  }
}
