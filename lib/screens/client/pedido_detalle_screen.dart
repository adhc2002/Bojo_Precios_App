import 'package:flutter/material.dart';
import '../../helpers/imagen_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../constants/pedido_estados.dart';
import '../../helpers/whatsapp_helper.dart';
import '../../models/pedido.dart';
import '../../models/item_pedido.dart';
import '../../services/pedido_service.dart';
import '../../services/foto_perfil_service.dart';

class PedidoDetalleScreen extends StatefulWidget {
  final String pedidoId;
  const PedidoDetalleScreen({super.key, required this.pedidoId});

  @override
  State<PedidoDetalleScreen> createState() => _PedidoDetalleScreenState();
}

class _PedidoDetalleScreenState extends State<PedidoDetalleScreen>
    with SingleTickerProviderStateMixin {
  final PedidoService _pedidoService = PedidoService();
  final FotoPerfilService _fotoService = FotoPerfilService();
  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _textPrimary = Color(0xFF0F172A);
  static const _textMuted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);
  static const _colorPrimario = Color(0xFF2E7D32);
  static const _colorActual = Color(0xFF38BDF8);
  static const _colorError = Color(0xFFEF4444);
  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Color _estadoColor(PedidoEstado e) {
    if (e == PedidoEstado.cancelado || e == PedidoEstado.pagoRechazado)
      return _colorError;
    if (e == PedidoEstado.entregado || e == PedidoEstado.finalizado)
      return _colorPrimario;
    if (e == PedidoEstado.pagoPendiente || e == PedidoEstado.pagoEnVerificacion)
      return const Color(0xFFF59E0B);
    if ({
      PedidoEstado.preparando,
      PedidoEstado.preparado,
      PedidoEstado.procesadoEnCaja,
    }.contains(e))
      return const Color(0xFF8B5CF6);
    if ({
      PedidoEstado.listoParaRetiro,
      PedidoEstado.asignadoADelivery,
      PedidoEstado.enRuta,
    }.contains(e))
      return _colorActual;
    return _textMuted;
  }

  Color _pagoColor(EstadoPago e) {
    if (e == EstadoPago.pendiente) return const Color(0xFFF59E0B);
    if (e == EstadoPago.confirmado) return _colorPrimario;
    if (e == EstadoPago.rechazado) return _colorError;
    return const Color(0xFF8B5CF6);
  }

  String _pagoTexto(EstadoPago e) => switch (e) {
    EstadoPago.pendiente => 'Pendiente',
    EstadoPago.reportado => 'Reportado',
    EstadoPago.enVerificacion => 'En Verificación',
    EstadoPago.confirmado => 'Confirmado',
    EstadoPago.rechazado => 'Rechazado',
  };

  Widget _sectionTitle(String text) => Text(
    text,
    style: GoogleFonts.philosopher(
      color: _textPrimary,
      fontWeight: FontWeight.bold,
      fontSize: 16,
    ),
  );

  Widget _infoRow(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, color: _textMuted, size: 16),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.dmSans(
              color: _textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('pedidos')
          .doc(widget.pedidoId)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData)
          return const Scaffold(
            backgroundColor: _bg,
            body: Center(
              child: CircularProgressIndicator(color: _colorPrimario),
            ),
          );
        final data = snap.data!.data() as Map<String, dynamic>?;
        if (data == null)
          return const Scaffold(
            backgroundColor: _bg,
            body: Center(child: Text('Pedido no encontrado')),
          );
        final pedido = Pedido.fromMap(data);
        final flujo = pedido.esDelivery
            ? PedidoEstados.flujoDelivery
            : PedidoEstados.flujoApartado;
        return Scaffold(
          backgroundColor: _bg,
          appBar: _buildAppBar(pedido),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Column(
                    children: [
                      _buildTimeline(pedido, flujo),
                      const SizedBox(height: 20),
                      _buildResumen(pedido),
                      const SizedBox(height: 16),
                      if (pedido.tieneFaltantes ||
                          pedido.items.any(
                            (it) => it.estado == ItemEstado.faltante.name,
                          )) ...[
                        _buildFaltantes(pedido),
                        const SizedBox(height: 16),
                      ],
                      _buildPago(pedido),
                      if (pedido.facturaNumero != null) ...[
                        const SizedBox(height: 16),
                        _buildFactura(pedido),
                      ],
                      if (!pedido.esDelivery &&
                          pedido.estado == PedidoEstado.listoParaRetiro &&
                          pedido.codigoRetiro != null) ...[
                        const SizedBox(height: 16),
                        _buildCodigoRetiro(pedido),
                      ],
                      if (pedido.esDelivery &&
                          {
                            PedidoEstado.asignadoADelivery,
                            PedidoEstado.enRuta,
                            PedidoEstado.llegoAlDestino,
                          }.contains(pedido.estado) &&
                          pedido.codigoEntrega != null) ...[
                        const SizedBox(height: 16),
                        _buildCodigoEntrega(pedido),
                      ],
                    ],
                  ),
                ),
              ),
              _buildActions(pedido),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(Pedido p) => AppBar(
    backgroundColor: _bg,
    elevation: 0,
    leading: IconButton(
      icon: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _border),
        ),
        child: const Icon(
          Icons.arrow_back_rounded,
          color: _textPrimary,
          size: 20,
        ),
      ),
      onPressed: () => Navigator.pop(context),
    ),
    title: Row(
      children: [
        Expanded(
          child: Text(
            'Pedido #${p.codigo}',
            style: GoogleFonts.philosopher(
              color: _textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _estadoColor(p.estado).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(p.iconoEstado, style: const TextStyle(fontSize: 12)),
              const SizedBox(width: 5),
              Text(
                p.nombreEstado,
                style: GoogleFonts.dmSans(
                  color: _estadoColor(p.estado),
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
    titleSpacing: 8,
  );

  Widget _buildTimeline(Pedido p, List<PedidoEstado> flujo) {
    final hMap = <String, HistorialEstado>{
      for (final h in p.historial) h.estado: h,
    };
    final ci = flujo.indexOf(p.estado);
    final cancelled =
        p.estado == PedidoEstado.cancelado ||
        p.estado == PedidoEstado.pagoRechazado;
    final esTerminal =
        p.estado == PedidoEstado.finalizado ||
        p.estado == PedidoEstado.cancelado ||
        p.estado == PedidoEstado.pagoRechazado;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Seguimiento del Pedido'),
          const SizedBox(height: 16),
          ...List.generate(flujo.length, (i) {
            final e = flujo[i];
            final h = hMap[e.name];
            final done = i < ci || (cancelled && i > ci);
            return _TimelineNode(
              icon: PedidoEstados.iconos[e] ?? '⚪',
              titulo: PedidoEstados.nombres[e] ?? e.name,
              subtitulo: h?.observaciones,
              fecha: h?.fecha != null
                  ? DateFormat('dd/MM/yyyy HH:mm').format(h!.fecha)
                  : null,
              completado: (done && !cancelled) || (esTerminal && i == ci),
              actual: e == p.estado && !cancelled && !esTerminal,
              esUltimo: i == flujo.length - 1,
              pulseCtrl: _pulseCtrl,
              isCancelled: cancelled && i > ci,
            );
          }),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _buildResumen(Pedido p) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Resumen'),
        const SizedBox(height: 12),
        ...p.items.map(
          (it) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    height: 44,
                    color: const Color(0xFFF1F5F1),
                    child: it.imagen?.isNotEmpty == true
                        ? Image.network(
                            urlImagenOptimizada(it.imagen!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.inventory_2_outlined,
                              color: _colorPrimario,
                              size: 18,
                            ),
                          )
                        : const Icon(
                            Icons.inventory_2_outlined,
                            color: _colorPrimario,
                            size: 18,
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _colorPrimario.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${it.cantidad.toStringAsFixed(it.cantidad == it.cantidad.roundToDouble() ? 0 : 1)}x',
                    style: GoogleFonts.firaCode(
                      fontWeight: FontWeight.w900,
                      color: _colorPrimario,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        it.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.dmSans(
                          color: _textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (it.presentacionNombre?.isNotEmpty == true)
                        Text(
                          it.presentacionNombre!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            color: _textMuted,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  'Bs. ${it.subtotalBs.toStringAsFixed(2)}',
                  style: GoogleFonts.firaCode(
                    color: _textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 24, color: _border),
        _totalRow('Subtotal', p.subtotalBs),
        if (p.deliveryCostoUsd > 0)
          _totalRow('Delivery', p.deliveryCostoUsd, isUsd: true),
        if (p.aplicaIgtf && p.totalIgtfUsd > 0)
          _totalRow('IGTF', p.totalIgtfUsd, isUsd: true),
        const SizedBox(height: 8),
        _totalRow('Total', p.totalFinalBs, bold: true),
      ],
    ),
  ).animate().fadeIn(duration: 300.ms, delay: 100.ms);

  Widget _totalRow(
    String label,
    double amt, {
    bool bold = false,
    bool isUsd = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.dmSans(
            color: _textMuted,
            fontSize: 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
        Text(
          isUsd
              ? '\$${amt.toStringAsFixed(2)}'
              : 'Bs. ${amt.toStringAsFixed(2)}',
          style: GoogleFonts.firaCode(
            color: bold ? _textPrimary : _textMuted,
            fontSize: bold ? 16 : 13,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _buildFaltantes(Pedido p) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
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
            const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFF59E0B),
              size: 18,
            ),
            const SizedBox(width: 8),
            _sectionTitle('Faltantes'),
          ],
        ),
        const SizedBox(height: 12),
        ...p.items.asMap().entries.where((entry) => entry.value.estado == ItemEstado.faltante.name).map((
          entry,
        ) {
          final index = entry.key;
          final item = entry.value;
          final respuesta = p.respuestasIncidencias['item_$index'];
          final respuestaMap = respuesta is Map
              ? Map<String, dynamic>.from(respuesta)
              : null;
          final propuesta = item.propuestaSustitucion;
          final estadoRespuesta = respuestaMap?['accion']?.toString();
          final cantidadFaltante = item.cantidadPreparada > 0
              ? item.cantidad - item.cantidadPreparada
              : item.cantidad;
          final reembolso = item.precioBs * cantidadFaltante;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7).withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.nombre,
                            style: GoogleFonts.dmSans(
                              color: _textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${cantidadFaltante.toStringAsFixed(cantidadFaltante == cantidadFaltante.roundToDouble() ? 0 : 1)} unidades faltantes • ${item.motivoFaltante ?? 'No disponible'}',
                            style: GoogleFonts.dmSans(
                              color: _textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Bs. ${reembolso.toStringAsFixed(2)}',
                      style: GoogleFonts.firaCode(
                        color: _colorError,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (propuesta != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'El socio propone: ${propuesta['nombre'] ?? 'Reemplazo'} · Bs. ${((propuesta['precio_bs'] ?? 0) as num).toDouble().toStringAsFixed(2)} c/u',
                    style: GoogleFonts.dmSans(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (propuesta['diferencia_total_bs'] != null)
                    Text(
                      ((propuesta['diferencia_total_bs'] as num).toDouble() > 0)
                          ? 'Diferencia a transferir: Bs. ${(propuesta['diferencia_total_bs'] as num).toDouble().toStringAsFixed(2)}'
                          : 'Diferencia a tu favor: Bs. ${(-(propuesta['diferencia_total_bs'] as num).toDouble()).toStringAsFixed(2)}',
                      style: GoogleFonts.dmSans(
                        color: _colorPrimario,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
                if (estadoRespuesta != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    estadoRespuesta == 'reembolso'
                        ? 'Solicitaste el reembolso. El socio debe revisarlo.'
                        : estadoRespuesta == 'aceptar_sustitucion'
                        ? 'Aceptaste la sustitución. El socio debe confirmar el pago si hay diferencia.'
                        : 'Respuesta enviada; pendiente de revisión del socio.',
                    style: GoogleFonts.dmSans(
                      color: _colorPrimario,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (estadoRespuesta == 'aceptar_sustitucion' &&
                      ((propuesta?['diferencia_total_bs'] ?? 0) as num)
                              .toDouble() >
                          0) ...[
                    const SizedBox(height: 8),
                    if (respuestaMap?['comprobante_diferencia_url']
                            ?.toString()
                            .isNotEmpty ==
                        true) ...[
                      Text(
                        'Comprobante enviado · ${respuestaMap?['pago_diferencia_estado'] == 'verificado'
                            ? 'Verificado'
                            : respuestaMap?['pago_diferencia_estado'] == 'rechazado'
                            ? 'Rechazado'
                            : 'Pendiente de revisión'}',
                        style: GoogleFonts.dmSans(
                          color: _textMuted,
                          fontSize: 11,
                        ),
                      ),
                      if (respuestaMap?['pago_diferencia_estado'] ==
                          'rechazado')
                        OutlinedButton.icon(
                          onPressed: () => _subirComprobanteDiferencia(index),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Enviar otro comprobante'),
                        ),
                    ] else
                      OutlinedButton.icon(
                        onPressed: () => _subirComprobanteDiferencia(index),
                        icon: const Icon(Icons.upload_file_rounded, size: 16),
                        label: const Text(
                          'Enviar comprobante de transferencia',
                        ),
                      ),
                  ],
                ] else ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _responderReembolso(p, index),
                        icon: const Icon(
                          Icons.currency_exchange_rounded,
                          size: 16,
                        ),
                        label: const Text('Solicitar reembolso'),
                      ),
                      if (propuesta != null)
                        FilledButton.icon(
                          onPressed: () =>
                              _responderSustitucion(p, index, propuesta),
                          icon: const Icon(Icons.check_rounded, size: 16),
                          label: Text(
                            (propuesta['diferencia_total_bs'] as num? ?? 0) > 0
                                ? 'Aceptar y pagar diferencia'
                                : 'Aceptar reemplazo',
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          );
        }),
        if (p.totalReembolso > 0) ...[
          const Divider(height: 16, color: _border),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total reembolso',
                style: GoogleFonts.dmSans(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Bs. ${p.totalReembolso.toStringAsFixed(2)}',
                style: GoogleFonts.firaCode(
                  color: _colorError,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        _actionBtn(
          'Cómo resolverlo en la app / WhatsApp',
          Icons.help_outline_rounded,
          const Color(0xFF25D366),
          () => _mostrarGuiaIncidencia(p),
          outlined: true,
        ),
      ],
    ),
  ).animate().fadeIn(duration: 300.ms, delay: 200.ms);

  Future<void> _responderReembolso(Pedido pedido, int itemIndex) async {
    try {
      await _pedidoService.responderIncidencia(
        pedidoId: widget.pedidoId,
        itemIndex: itemIndex,
        respuesta: {'accion': 'reembolso'},
      );
      if (mounted)
        _snack('Solicitud de reembolso enviada al socio.', _colorPrimario);
    } catch (e) {
      if (mounted) _snack('No se pudo enviar la respuesta: $e', _colorError);
    }
  }

  Future<void> _subirComprobanteDiferencia(int itemIndex) async {
    try {
      final archivo = await _fotoService.seleccionar();
      if (archivo == null) return;
      final url = await _fotoService.subir(archivo);
      if (url == null || url.isEmpty) {
        throw Exception('No se pudo subir la imagen.');
      }
      await _pedidoService.adjuntarComprobanteDiferencia(
        pedidoId: widget.pedidoId,
        itemIndex: itemIndex,
        imageUrl: url,
      );
      if (mounted) {
        _snack(
          'Comprobante enviado. El socio verificará la transferencia.',
          _colorPrimario,
        );
      }
    } catch (e) {
      if (mounted) {
        _snack('No se pudo enviar el comprobante: $e', _colorError);
      }
    }
  }

  Future<void> _responderSustitucion(
    Pedido pedido,
    int itemIndex,
    Map<String, dynamic> propuesta,
  ) async {
    final diferencia = ((propuesta['diferencia_total_bs'] ?? 0) as num)
        .toDouble();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar sustitución'),
        content: Text(
          diferencia > 0
              ? 'Aceptas el reemplazo. Antes de facturar deberás transferir Bs. ${diferencia.toStringAsFixed(2)} y enviar el comprobante.'
              : diferencia < 0
              ? 'Aceptas el reemplazo. La diferencia a tu favor (Bs. ${(-diferencia).toStringAsFixed(2)}) quedará para revisión del socio.'
              : '¿Aceptas el reemplazo propuesto por el socio?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ahora no'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await _pedidoService.responderIncidencia(
        pedidoId: widget.pedidoId,
        itemIndex: itemIndex,
        respuesta: {
          'accion': 'aceptar_sustitucion',
          'producto_id': propuesta['producto_id'],
          'nombre': propuesta['nombre'],
          'diferencia_total_bs': diferencia,
        },
      );
      if (mounted)
        _snack(
          'Respuesta enviada. El socio revisará la sustitución y el pago.',
          _colorPrimario,
        );
    } catch (e) {
      if (mounted) _snack('No se pudo enviar la respuesta: $e', _colorError);
    }
  }

  Future<void> _mostrarGuiaIncidencia(Pedido pedido) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resolver una incidencia'),
        content: const Text(
          '1. Abre Mis pedidos y entra a este pedido.\n'
          '2. En la sección Faltantes, elige “Solicitar reembolso” o acepta el reemplazo propuesto.\n'
          '3. Si el reemplazo cuesta más, realiza la transferencia y envía el comprobante desde el pedido antes de facturar.\n\n'
          'También puedes enviar esta incidencia por WhatsApp para recibir ayuda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _abrirWhatsApp(pedido, incidencia: true);
            },
            icon: const Icon(Icons.chat_rounded),
            label: const Text('Ir a WhatsApp'),
          ),
        ],
      ),
    );
  }

  Widget _buildPago(Pedido p) {
    final metodo = p.nombreMetodoPago;
    final cp = _pagoColor(p.estadoPago);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Pago'),
          const SizedBox(height: 12),
          _infoRow(Icons.payments_outlined, 'Método', metodo),
          if (p.monedaEfectivo != null)
            _infoRow(
              Icons.monetization_on_outlined,
              'Moneda',
              p.monedaEfectivo!.toUpperCase(),
            ),
          if (p.montoEntregado != null && p.montoEntregado! > 0)
            _infoRow(
              Icons.attach_money_rounded,
              'Monto entregado',
              '\$${p.montoEntregado!.toStringAsFixed(2)}',
            ),
          if (p.bancoDestino != null && p.bancoDestino!.isNotEmpty)
            _infoRow(
              Icons.account_balance_rounded,
              'Banco destino',
              p.bancoDestino!,
            ),
          if (p.referenciaPago != null && p.referenciaPago!.isNotEmpty)
            _infoRow(Icons.tag_rounded, 'Referencia', p.referenciaPago!),
          if (p.titularCedula != null && p.titularCedula!.isNotEmpty)
            _infoRow(
              Icons.person_outline_rounded,
              'Cédula titular',
              p.titularCedula!,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.info_outline_rounded, color: cp, size: 16),
              const SizedBox(width: 8),
              Text(
                'Estado:',
                style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cp.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _pagoTexto(p.estadoPago),
                  style: GoogleFonts.dmSans(
                    color: cp,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms, delay: 300.ms);
  }

  Widget _buildFactura(Pedido p) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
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
            const Icon(
              Icons.receipt_long_rounded,
              color: _colorPrimario,
              size: 18,
            ),
            const SizedBox(width: 8),
            _sectionTitle('Factura'),
          ],
        ),
        const SizedBox(height: 12),
        _infoRow(Icons.tag_rounded, 'Número', p.facturaNumero!),
        if (p.cajaFisicaId != null)
          _infoRow(Icons.store_rounded, 'Caja', p.cajaFisicaId!),
      ],
    ),
  ).animate().fadeIn(duration: 300.ms, delay: 400.ms);

  Widget _buildCodigoRetiro(Pedido p) =>
      Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _colorPrimario, width: 2),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.vpn_key_rounded,
                  color: _colorPrimario,
                  size: 32,
                ),
                const SizedBox(height: 8),
                _sectionTitle('Código de Retiro'),
                const SizedBox(height: 4),
                Text(
                  'Presenta este código al retirar tu pedido',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Text(
                  p.codigoRetiro!,
                  style: GoogleFonts.firaCode(
                    color: _colorPrimario,
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 12,
                  ),
                ),
              ],
            ),
          )
          .animate()
          .fadeIn(duration: 300.ms, delay: 500.ms)
          .scale(
            begin: const Offset(0.95, 0.95),
            end: const Offset(1, 1),
            duration: 400.ms,
            curve: Curves.easeOut,
          );

  Widget _buildCodigoEntrega(Pedido p) =>
      Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.orange.shade300, width: 2),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.local_shipping_rounded,
                  color: Colors.orange.shade700,
                  size: 32,
                ),
                const SizedBox(height: 8),
                _sectionTitle('Código de Entrega'),
                const SizedBox(height: 4),
                Text(
                  'Comparte este código con el repartidor',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Text(
                  p.codigoEntrega!,
                  style: GoogleFonts.firaCode(
                    color: Colors.orange.shade700,
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 12,
                  ),
                ),
              ],
            ),
          )
          .animate()
          .fadeIn(duration: 300.ms, delay: 500.ms)
          .scale(
            begin: const Offset(0.95, 0.95),
            end: const Offset(1, 1),
            duration: 400.ms,
            curve: Curves.easeOut,
          );

  Widget _buildActions(Pedido p) {
    final btns = <Widget>[];
    if (p.estado == PedidoEstado.pagoPendiente) {
      btns.add(
        _actionBtn(
          'YA REALICÉ EL PAGO',
          Icons.check_circle_outline_rounded,
          _colorPrimario,
          () => _dialogPago(p),
        ),
      );
    }
    if (p.estado == PedidoEstado.enRuta && p.esDelivery) {
      btns.add(
        _actionBtn(
          'Verificar entrega',
          Icons.verified_rounded,
          _colorActual,
          () => _dialogCodigo(p),
        ),
      );
    }
    if (p.estado == PedidoEstado.entregado) {
      btns.add(
        _actionBtn(
          'CONFIRMAR RECEPCIÓN',
          Icons.check_circle_rounded,
          _colorPrimario,
          () => _dialogFinalizar(p),
        ),
      );
    }
    // WhatsApp contacto - siempre visible cuando el pedido está activo
    if (p.estado != PedidoEstado.finalizado &&
        p.estado != PedidoEstado.cancelado) {
      btns.add(
        _actionBtn(
          'WhatsApp Soporte',
          Icons.chat_rounded,
          const Color(0xFF25D366),
          () => _abrirWhatsApp(p),
          outlined: true,
        ),
      );
    }
    if ({
      PedidoEstado.pagoPendiente,
      PedidoEstado.pagoEnVerificacion,
      PedidoEstado.pagoConfirmado,
      PedidoEstado.preparando,
    }.contains(p.estado)) {
      btns.add(
        _actionBtn(
          'Cancelar Pedido',
          Icons.cancel_outlined,
          _colorError,
          () => _dialogCancelar(p),
          outlined: true,
        ),
      );
    }
    if (btns.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: const BoxDecoration(color: _bg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: btns
            .map(
              (b) =>
                  Padding(padding: const EdgeInsets.only(bottom: 8), child: b),
            )
            .toList(),
      ),
    );
  }

  Widget _actionBtn(
    String label,
    IconData icon,
    Color color,
    VoidCallback on, {
    bool outlined = false,
  }) => SizedBox(
    width: double.infinity,
    height: 50,
    child: outlined
        ? OutlinedButton(
            onPressed: on,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: color, width: 1.5),
              foregroundColor: color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          )
        : ElevatedButton(
            onPressed: on,
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
  );

  void _dialogPago(Pedido p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Confirmar pago',
          style: GoogleFonts.philosopher(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Al confirmar, se enviará tu comprobante de pago para verificación.',
          style: GoogleFonts.dmSans(color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _snack('Pago reportado correctamente', _colorPrimario);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _colorPrimario,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Confirmar',
              style: GoogleFonts.dmSans(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _dialogCodigo(Pedido p) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Verificar entrega',
          style: GoogleFonts.philosopher(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Ingresa el código de verificación que te dio el repartidor.',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 4,
              style: GoogleFonts.firaCode(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                hintText: '0000',
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _colorActual, width: 2),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (ctrl.text.length == 4) {
                try {
                  await _pedidoService.confirmarEntrega(
                    pedidoId: widget.pedidoId,
                    usuarioId: p.clienteCedula,
                    usuarioNombre: p.clienteNombre,
                    codigoVerificacion: ctrl.text,
                  );
                  if (mounted) _snack('Entrega confirmada', _colorPrimario);
                } catch (e) {
                  if (mounted) _snack('Error: $e', _colorError);
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _colorActual,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Verificar',
              style: GoogleFonts.dmSans(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _dialogCancelar(Pedido p) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cancelar Pedido',
          style: GoogleFonts.philosopher(
            fontWeight: FontWeight.bold,
            color: _colorError,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '¿Estás seguro? Esta acción no se puede deshacer.',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              maxLines: 2,
              style: GoogleFonts.dmSans(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Motivo de cancelación...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _colorError, width: 2),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Volver', style: GoogleFonts.dmSans(color: _textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              if (ctrl.text.trim().isEmpty) {
                _snack('Ingresa un motivo', _colorError);
                return;
              }
              try {
                await _pedidoService.cancelarPedido(
                  pedidoId: widget.pedidoId,
                  motivo: ctrl.text.trim(),
                  usuarioId: p.clienteCedula,
                  usuarioNombre: p.clienteNombre,
                );
                if (mounted) _snack('Pedido cancelado', _colorError);
              } catch (e) {
                if (mounted) _snack('Error: $e', _colorError);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _colorError,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Cancelar Pedido',
              style: GoogleFonts.dmSans(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _dialogFinalizar(Pedido p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Confirmar Recepción',
          style: GoogleFonts.philosopher(
            fontWeight: FontWeight.bold,
            color: _colorPrimario,
          ),
        ),
        content: Text(
          '¿Confirmas que recibiste tu pedido correctamente?',
          style: GoogleFonts.dmSans(color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Aún no', style: GoogleFonts.dmSans(color: _textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _pedidoService.finalizarPedido(
                  pedidoId: widget.pedidoId,
                  usuarioId: p.clienteCedula,
                  usuarioNombre: p.clienteNombre,
                );
                if (mounted) _snack('¡Pedido finalizado!', _colorPrimario);
              } catch (e) {
                if (mounted) _snack('Error: $e', _colorError);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _colorPrimario,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Sí, lo recibí',
              style: GoogleFonts.dmSans(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirWhatsApp(Pedido p, {bool incidencia = false}) async {
    // Buscar el número de WhatsApp de soporte desde configuracion_app
    try {
      final doc = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('principal')
          .get();

      String numero = '';
      if (doc.exists && doc.data() != null) {
        final canales = doc.data()!['numeros_whatsapp'] as List<dynamic>?;
        if (canales != null && canales.isNotEmpty) {
          numero = canales.first['numero']?.toString() ?? '';
        }
      }

      if (numero.isEmpty) {
        if (mounted)
          _snack('No hay número de WhatsApp disponible', _colorError);
        return;
      }

      final String numeroWa = normalizarTelefonoWhatsApp(numero);
      if (numeroWa.isEmpty) {
        if (mounted) _snack('Número de WhatsApp inválido', _colorError);
        return;
      }

      // Construir mensaje con el código del pedido
      final mensaje = Uri.encodeComponent(
        incidencia
            ? 'Hola, necesito ayuda con una incidencia del pedido *${p.codigo}*.\n'
                  'Estoy en Mis pedidos > Pedido #${p.codigo} > Faltantes. Quiero solicitar reembolso o resolver la sustitución.\n'
                  '¿Me pueden guiar?'
            : 'Hola, necesito soporte con mi pedido *${p.codigo}*.\n'
                  'Estado: ${p.nombreEstado}\n'
                  'Cliente: ${p.clienteNombre}',
      );

      final uri = Uri.parse('https://wa.me/$numeroWa?text=$mensaje');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) _snack('No se pudo abrir WhatsApp', _colorError);
      }
    } catch (e) {
      if (mounted) _snack('Error al abrir WhatsApp: $e', _colorError);
    }
  }

  void _snack(String msg, Color bg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.dmSans()),
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _TimelineNode extends StatelessWidget {
  final String icon, titulo;
  final String? subtitulo, fecha;
  final bool completado, actual, esUltimo, isCancelled;
  final AnimationController pulseCtrl;

  const _TimelineNode({
    required this.icon,
    required this.titulo,
    this.subtitulo,
    this.fecha,
    required this.completado,
    required this.actual,
    required this.esUltimo,
    required this.pulseCtrl,
    this.isCancelled = false,
  });

  Color get _nodeColor {
    if (isCancelled) return _PedidoDetalleScreenState._colorError;
    if (actual) return _PedidoDetalleScreenState._colorActual;
    if (completado) return _PedidoDetalleScreenState._colorPrimario;
    return _PedidoDetalleScreenState._border;
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 32,
        child: Column(
          children: [
            _buildCircle(),
            if (!esUltimo)
              Container(
                width: 2,
                height: 40,
                margin: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: completado
                      ? _PedidoDetalleScreenState._colorPrimario
                      : _PedidoDetalleScreenState._border,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: GoogleFonts.dmSans(
                  color: actual || completado
                      ? _PedidoDetalleScreenState._textPrimary
                      : _PedidoDetalleScreenState._textMuted,
                  fontWeight: actual ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (subtitulo != null && subtitulo!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitulo!,
                  style: GoogleFonts.dmSans(
                    color: _PedidoDetalleScreenState._textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
              if (fecha != null) ...[
                const SizedBox(height: 2),
                Text(
                  fecha!,
                  style: GoogleFonts.firaCode(
                    color: _PedidoDetalleScreenState._textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );

  Widget _buildCircle() {
    if (actual) {
      return AnimatedBuilder(
        animation: pulseCtrl,
        builder: (_, __) {
          final s = 1.0 + (pulseCtrl.value * 0.2);
          final o = 0.3 + (pulseCtrl.value * 0.3);
          return SizedBox(
            width: 32,
            height: 32,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.scale(
                  scale: s,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _nodeColor.withValues(alpha: o),
                    ),
                  ),
                ),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _nodeColor,
                    boxShadow: [
                      BoxShadow(
                        color: _nodeColor.withValues(alpha: 0.4),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(icon, style: const TextStyle(fontSize: 10)),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _nodeColor,
        border: Border.all(
          color: isCancelled
              ? _PedidoDetalleScreenState._colorError
              : completado
              ? _PedidoDetalleScreenState._colorPrimario
              : _PedidoDetalleScreenState._border,
          width: completado ? 0 : 2,
        ),
      ),
      child: Center(
        child: completado
            ? const Icon(Icons.check_rounded, color: Colors.white, size: 12)
            : Text(icon, style: const TextStyle(fontSize: 8)),
      ),
    );
  }
}
