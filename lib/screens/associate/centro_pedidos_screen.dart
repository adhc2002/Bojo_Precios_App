import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/pedido_estados.dart';
import '../../helpers/whatsapp_helper.dart';
import '../../models/pedido.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';
import 'preparar_pedido_screen.dart';
import 'procesar_venta_screen.dart';
import 'verificar_pago_screen.dart';
import 'verificar_codigo_screen.dart';

const _bg = Color(0xFFF2F7F2);
const _card = Colors.white;
const _textPrimary = Color(0xFF0F172A);
const _textMuted = Color(0xFF737B74);
const _border = Color(0xFFE2E8E4);
const _primary = Color(0xFF2E7D32);

class CentroPedidosScreen extends StatefulWidget {
  const CentroPedidosScreen({super.key});

  @override
  State<CentroPedidosScreen> createState() => _CentroPedidosScreenState();
}

class _CentroPedidosScreenState extends State<CentroPedidosScreen>
    with SingleTickerProviderStateMixin {
  Future<void> _abrirMaps(String ubicacion) async {
    final raw = ubicacion.trim();
    if (raw.isEmpty) return;
    Uri? uri;
    if (raw.startsWith('http')) {
      uri = Uri.tryParse(raw);
    } else {
      uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(raw)}',
      );
    }
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Error abriendo Maps: $e');
    }
  }

  Future<void> _abrirWhatsApp(String celular) async {
    final local = normalizarTelefonoWhatsApp(celular);
    if (local.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$local');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Error abriendo WhatsApp: $e');
    }
  }

  late final TabController _tabs;
  final PedidoService _service = PedidoService();
  String _socioId = '';
  String _socioNombre = 'Socio';
  bool _loadingUser = true;

  static const _labels = [
    'Nuevos',
    'Preparando',
    'Incidencias',
    'Por Facturar',
    'Listos',
    'En Ruta',
    'Completados',
  ];

  static const _icons = [
    Icons.fiber_new_rounded,
    Icons.shopping_cart_outlined,
    Icons.warning_amber_rounded,
    Icons.receipt_long_outlined,
    Icons.check_circle_outline,
    Icons.local_shipping_outlined,
    Icons.task_alt_rounded,
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _labels.length, vsync: this);
    _cargarSocio();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _cargarSocio() async {
    final session = SessionService();
    if (!mounted) return;
    setState(() {
      _socioId = session.socioId;
      _socioNombre = session.socioNombre.isNotEmpty ? session.socioNombre : 'Socio';
      _loadingUser = false;
    });
  }

  String _normalized(Map<String, dynamic> data) {
    return PedidoEstados.normalizarEstadoLegacy(
      data['estado'],
      tipo: data['tipo']?.toString(),
    );
  }

  bool _matches(int tab, Map<String, dynamic> data) {
    final estado = _normalized(data);
    final faltantes = data['faltantes'];
    final tieneFaltantes = faltantes is List && faltantes.isNotEmpty;

    switch (tab) {
      case 0:
        return estado == PedidoEstado.pagoPendiente.name ||
            estado == PedidoEstado.pagoEnVerificacion.name;
      case 1:
        return estado == PedidoEstado.pagoConfirmado.name ||
            estado == PedidoEstado.preparando.name;
      case 2:
        return tieneFaltantes &&
            estado != PedidoEstado.entregado.name &&
            estado != PedidoEstado.finalizado.name &&
            estado != PedidoEstado.cancelado.name;
      case 3:
        return estado == PedidoEstado.preparado.name;
      case 4:
        return estado == PedidoEstado.procesadoEnCaja.name ||
            estado == PedidoEstado.listoParaRetiro.name ||
            estado == PedidoEstado.asignadoADelivery.name;
      case 5:
        return estado == PedidoEstado.enRuta.name ||
            estado == PedidoEstado.llegoAlDestino.name;
      case 6:
        return estado == PedidoEstado.entregado.name ||
            estado == PedidoEstado.finalizado.name;
      default:
        return false;
    }
  }

  Color _statusColor(String estado) {
    switch (estado) {
      case 'pagoPendiente':
      case 'pagoEnVerificacion':
        return Colors.orange;
      case 'pagoConfirmado':
      case 'preparando':
        return Colors.blue;
      case 'preparado':
        return Colors.teal;
      case 'procesadoEnCaja':
      case 'listoParaRetiro':
        return Colors.green;
      case 'asignadoADelivery':
        return Colors.indigo;
      case 'enRuta':
        return Colors.deepPurple;
      case 'entregado':
      case 'finalizado':
        return Colors.grey;
      case 'cancelado':
      case 'pagoRechazado':
        return Colors.red;
      default:
        return _textMuted;
    }
  }

  String _statusLabel(Map<String, dynamic> data) {
    return PedidoEstados.label(data['estado'], tipo: data['tipo']?.toString());
  }

  DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  String _ago(dynamic value) {
    final date = _date(value);
    if (date == null) return '';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${date.day}/${date.month}';
  }

  bool _esDelivery(Map<String, dynamic> data) =>
      (data['tipo']?.toString() ?? '') == TipoPedido.delivery.name;

  bool _pendienteAsignacionDelivery(Map<String, dynamic> data) =>
      _esDelivery(data) &&
      _normalized(data) == PedidoEstado.procesadoEnCaja.name &&
      data['delivery_pendiente_asignacion'] == true;

  void _snack(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? _primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _mostrarAsignacionDelivery(Map<String, dynamic> raw) async {
    final pedido = Pedido.fromMap({...raw, 'id': raw['id']});
    final deliveriesFuture = _service.obtenerDeliveriesDisponibles(
      sede: pedido.sede,
      zona: pedido.clienteZona,
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: .72,
        minChildSize: .45,
        maxChildSize: .92,
        expand: false,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: deliveriesFuture,
            builder: (context, snap) {
              final disponibles = snap.data ?? const <Map<String, dynamic>>[];
              return ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: _border,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.indigo.withOpacity(.10),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.delivery_dining_rounded,
                            color: Colors.indigo),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Asignar Delivery',
                              style: GoogleFonts.dmSans(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: _textPrimary,
                              ),
                            ),
                            Text(
                              '${pedido.codigo} · ${pedido.clienteZona ?? 'Zona no indicada'}',
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: _textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.indigo.withOpacity(.06),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            color: Colors.indigo),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            pedido.clienteDireccion ?? 'Dirección no registrada',
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w600,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (snap.hasError)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'No se pudieron cargar los deliveries disponibles.\n${snap.error}',
                        style: GoogleFonts.dmSans(color: Colors.redAccent),
                      ),
                    )
                  else if (disponibles.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(.08),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.orange.withOpacity(.20)),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.person_search_outlined,
                              size: 42, color: Colors.orange),
                          const SizedBox(height: 10),
                          Text(
                            'No hay deliveries disponibles',
                            style: GoogleFonts.dmSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Revisa que exista un asociado activo, con Delivery habilitado, disponible y con cobertura para esta sede/zona.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...disponibles.map(
                      (delivery) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _deliveryCandidateTile(
                          context,
                          pedido,
                          delivery,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _deliveryCandidateTile(
    BuildContext ctx,
    Pedido pedido,
    Map<String, dynamic> delivery,
  ) {
    final nombre = delivery['nombre']?.toString() ?? 'Delivery';
    final vehiculo = delivery['vehiculo']?.toString() ?? '';
    final placa = delivery['placa']?.toString() ?? '';
    final id = delivery['id']?.toString() ?? '';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _primary.withOpacity(.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.delivery_dining_rounded, color: _primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre,
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w800, color: _textPrimary)),
                const SizedBox(height: 3),
                Text(
                  [vehiculo, placa].where((e) => e.isNotEmpty).join(' · '),
                  style: GoogleFonts.dmSans(fontSize: 11, color: _textMuted),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: id.isEmpty
                ? null
                : () async {
                    try {
                      await _service.asignarDelivery(
                        pedidoId: pedido.id!,
                        deliveryId: id,
                        deliveryNombre: nombre,
                        usuarioId: _socioId,
                        usuarioNombre: 'Centro de Pedidos',
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      _snack('Delivery $nombre asignado. Se envió la notificación.');
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(e.toString().replaceFirst('Exception: ', '')),
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    }
                  },
            icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
            label: const Text('Asignar'),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirPedido(Map<String, dynamic> raw, int tab) async {
    final data = Map<String, dynamic>.from(raw);
    data['id'] = raw['id'];
    final pedido = Pedido.fromMap(data);
    final estado = _normalized(data);

    if (_pendienteAsignacionDelivery(data)) {
      await _mostrarAsignacionDelivery(data);
      return;
    }

    Widget? screen;
    if (estado == PedidoEstado.pagoPendiente.name ||
        estado == PedidoEstado.pagoEnVerificacion.name) {
      screen = VerificarPagoScreen(pedido: pedido);
    } else if (estado == PedidoEstado.pagoConfirmado.name ||
        estado == PedidoEstado.preparando.name ||
        tab == 2) {
      screen = PrepararPedidoScreen(pedido: pedido);
    } else if (estado == PedidoEstado.preparado.name) {
      screen = ProcesarVentaScreen(pedido: pedido);
    }

    if (screen != null) {
      Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => screen!));
    } else {
      _mostrarDetalle(data);
    }
  }

  Future<void> _cancelarPedido(Map<String, dynamic> order) async {
    final ctrl = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
              style: GoogleFonts.dmSans(color: _textMuted, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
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
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancelar pedido'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;

    try {
      await _service.cancelarPedido(
        pedidoId: (order['id'] ?? '').toString(),
        motivo: ctrl.text.trim().isEmpty
            ? 'Cancelado desde Centro de Pedidos'
            : ctrl.text.trim(),
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
      );
      if (mounted) _snack('Pedido cancelado.', backgroundColor: Colors.redAccent);
    } catch (e) {
      if (mounted) {
        _snack(
          e.toString().replaceFirst('Exception: ', ''),
          backgroundColor: Colors.redAccent,
        );
      }
    }
  }

  void _mostrarDetalle(Map<String, dynamic> order) {
    final productos = (order['items'] is List)
        ? List<dynamic>.from(order['items'] as List)
        : <dynamic>[];
    final estadoDetalle = _normalized(order);
    final cancelable = estadoDetalle != PedidoEstado.cancelado.name &&
        estadoDetalle != PedidoEstado.finalizado.name &&
        estadoDetalle != PedidoEstado.entregado.name;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: .65,
        minChildSize: .35,
        maxChildSize: .92,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _border,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                order['codigo']?.toString() ?? 'Sin código',
                style: GoogleFonts.dmSans(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                order['cliente_nombre']?.toString() ?? 'Cliente',
                style: GoogleFonts.dmSans(color: _textMuted),
              ),
              if ((order['cliente_cedula'] ?? '').toString().isNotEmpty)
                Text(
                  'C.I. ${order['cliente_cedula']}',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13),
                ),
              if ((order['cliente_celular'] ?? '').toString().isNotEmpty)
                Text(
                  'Cel: ${order['cliente_celular']}',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13),
                ),
              if ((order['cliente_direccion'] ?? '').toString().isNotEmpty)
                Text(
                  order['cliente_direccion'].toString(),
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13),
                ),
              if ((order['cliente_ubicacion'] ?? '').toString().isNotEmpty ||
                  (order['cliente_celular'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      if ((order['cliente_ubicacion'] ?? '')
                          .toString()
                          .isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _abrirMaps(order['cliente_ubicacion'].toString()),
                            icon: const Icon(Icons.map_outlined, size: 18),
                            label: const Text('Maps'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primary,
                              side: const BorderSide(color: _border),
                            ),
                          ),
                        ),
                      if ((order['cliente_ubicacion'] ?? '')
                              .toString()
                              .isNotEmpty &&
                          (order['cliente_celular'] ?? '').toString().isNotEmpty)
                        const SizedBox(width: 8),
                      if ((order['cliente_celular'] ?? '').toString().isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _abrirWhatsApp(order['cliente_celular'].toString()),
                            icon: const Icon(Icons.chat_outlined, size: 18),
                            label: const Text('WhatsApp'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primary,
                              side: const BorderSide(color: _border),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Chip(
                avatar: const Icon(Icons.circle, size: 10),
                label: Text(
                  _statusLabel(order),
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.w600),
                ),
                backgroundColor: _statusColor(
                  _normalized(order),
                ).withOpacity(.10),
                side: BorderSide.none,
              ),
              const Divider(height: 28),
              Text(
                'Productos (${productos.length})',
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...productos.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item is Map ? item['nombre']?.toString() ?? '' : '',
                          style: GoogleFonts.dmSans(color: _textPrimary),
                        ),
                      ),
                      Text(
                        'x${item is Map ? item['cantidad'] ?? 0 : 0}',
                        style: GoogleFonts.dmSans(color: _textMuted),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total',
                    style: GoogleFonts.dmSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                  Text(
                    'Bs. ${((order['total_final_bs'] ?? order['total_bs'] ?? 0) as num).toDouble().toStringAsFixed(2)}',
                    style: GoogleFonts.firaCode(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _primary,
                    ),
                  ),
                ],
              ),
              if (cancelable) ...[
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _cancelarPedido(order),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('CANCELAR PEDIDO'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cardPedido(Map<String, dynamic> order, int tab) {
    final estado = _normalized(order);
    final color = _statusColor(estado);
    final items = order['items'] is List ? order['items'] as List : const [];
    final faltantes = order['faltantes'] is List
        ? order['faltantes'] as List
        : const [];

    return InkWell(
      onTap: () => _abrirPedido(order, tab),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.03),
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
                Expanded(
                  child: Text(
                    order['codigo']?.toString() ?? 'Sin código',
                    style: GoogleFonts.firaCode(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(.10),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    _statusLabel(order),
                    style: GoogleFonts.dmSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              order['cliente_nombre']?.toString() ?? 'Cliente',
              style: GoogleFonts.dmSans(fontSize: 13, color: _textMuted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.shopping_bag_outlined, size: 15, color: _textMuted),
                const SizedBox(width: 5),
                Text(
                  '${items.length} productos',
                  style: GoogleFonts.dmSans(fontSize: 12, color: _textMuted),
                ),
                const Spacer(),
                if (faltantes.isNotEmpty) ...[
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: Colors.orange,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Incidencia',
                    style: GoogleFonts.dmSans(
                      fontSize: 11,
                      color: Colors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Text(
                  'Bs. ${((order['total_final_bs'] ?? order['total_bs'] ?? 0) as num).toDouble().toStringAsFixed(2)}',
                  style: GoogleFonts.firaCode(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _primary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _ago(order['fecha_actualizacion'] ?? order['fecha_creacion']),
                  style: GoogleFonts.dmSans(fontSize: 10, color: _textMuted),
                ),
              ],
            ),
            if (_pendienteAsignacionDelivery(order)) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _mostrarAsignacionDelivery(order),
                  icon: const Icon(Icons.delivery_dining_rounded),
                  label: const Text('ASIGNAR DELIVERY'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(duration: 220.ms).slideY(begin: .03, end: 0);
  }

  Widget _tabView(int tab) {
    if (_loadingUser) {
      return const Center(child: CircularProgressIndicator(color: _primary));
    }
    if (_socioId.isEmpty) {
      return Center(
        child: Text(
          'No se encontró la sesión del socio.',
          style: GoogleFonts.dmSans(color: _textMuted),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _service.streamPedidosCrudosPorSocio(_socioId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _primary),
          );
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No se pudieron cargar los pedidos.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(color: Colors.redAccent),
              ),
            ),
          );
        }

        final orders =
            (snapshot.data?.docs ?? [])
                .map((doc) {
                  final data = Map<String, dynamic>.from(doc.data());
                  data['id'] = doc.id;
                  return data;
                })
                .where((data) => _matches(tab, data))
                .toList()
              ..sort((a, b) {
                final da =
                    _date(a['fecha_actualizacion'] ?? a['fecha_creacion']) ??
                    DateTime(2000);
                final db =
                    _date(b['fecha_actualizacion'] ?? b['fecha_creacion']) ??
                    DateTime(2000);
                return db.compareTo(da);
              });

        if (orders.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(_icons[tab], size: 48, color: _border),
                const SizedBox(height: 12),
                Text(
                  'Sin pedidos',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w700,
                    color: _textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Esta bandeja se actualiza automáticamente.',
                  style: GoogleFonts.dmSans(fontSize: 12, color: _textMuted),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          itemCount: orders.length,
          itemBuilder: (_, index) => _cardPedido(orders[index], tab),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _textPrimary,
        elevation: 0,
        title: Text(
          'Centro de Pedidos',
          style: GoogleFonts.philosopher(
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: _textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const VerificarCodigoScreen(),
                  ),
                );
              },
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.qr_code_scanner_rounded,
                  color: _primary,
                  size: 20,
                ),
              ),
              tooltip: 'Verificar código de pedido',
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: _primary,
          unselectedLabelColor: _textMuted,
          indicatorColor: _primary,
          indicatorWeight: 3,
          tabs: List.generate(
            _labels.length,
            (index) =>
                Tab(icon: Icon(_icons[index], size: 16), text: _labels[index]),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: List.generate(_labels.length, _tabView),
      ),
    );
  }
}
