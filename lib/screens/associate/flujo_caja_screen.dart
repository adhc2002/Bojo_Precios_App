import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import '../../services/flujo_caja_service.dart';
import '../../helpers/whatsapp_helper.dart';
import '../../models/caja_apertura.dart';
import '../../services/session_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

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

class FlujoCajaScreen extends StatefulWidget {
  const FlujoCajaScreen({super.key});

  @override
  State<FlujoCajaScreen> createState() => _FlujoCajaScreenState();
}

class _FlujoCajaScreenState extends State<FlujoCajaScreen> {
  final _flujoService = FlujoCajaService();
  late String _socioId;
  FlujoResumen? _resumen;
  bool _cargando = true;

  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _textPrimary = Color(0xFF0F172A);
  static const _textMuted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);
  static const _colorPrimario = Color(0xFF2E7D32);
  static const _cajaColor = Color(0xFFCA8A04);

  @override
  void initState() {
    super.initState();
    _socioId = SessionService().socioId;
    _cargarResumen();
  }

  Future<void> _cargarResumen() async {
    final resumen = await _flujoService.calcularResumen(_socioId);
    if (mounted) {
      setState(() {
        _resumen = resumen;
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Flujo de Caja',
          style: GoogleFonts.philosopher(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: _textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: _cargando
          ? const Center(
              child: CircularProgressIndicator(color: _colorPrimario),
            )
          : RefreshIndicator(
              onRefresh: _cargarResumen,
              color: _colorPrimario,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildResumenCard(),
                    const SizedBox(height: 20),
                    _sectionTitle('Transacciones de Hoy'),
                    const SizedBox(height: 12),
                    _buildTransaccionesList(),
                    const SizedBox(height: 20),
                    _sectionTitle('Historial de Cajas'),
                    const SizedBox(height: 12),
                    _buildHistorial(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _sectionTitle(String t) => Text(
    t,
    style: GoogleFonts.dmSans(
      fontSize: 13,
      fontWeight: FontWeight.bold,
      color: _textMuted,
      letterSpacing: 1,
    ),
  );

  Widget _buildResumenCard() {
    if (_resumen == null) return const SizedBox();
    final r = _resumen!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: _cajaColor.withValues(alpha: 0.06),
            blurRadius: 15,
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _cajaColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: _cajaColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Resumen del Día',
                style: GoogleFonts.philosopher(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildMetrica(
                  'Saldo Inicial',
                  'Bs. ${r.saldoInicial.toStringAsFixed(2)}',
                  _textMuted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetrica(
                  'Ventas',
                  'Bs. ${r.totalVentas.toStringAsFixed(2)}',
                  _colorPrimario,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetrica(
                  'Esperado',
                  'Bs. ${r.saldoEsperado.toStringAsFixed(2)}',
                  _cajaColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildMetrica(
                  'Pedidos',
                  '${r.totalPedidos}',
                  _textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetrica(
                  'Pagados',
                  '${r.pedidosPagados}',
                  _colorPrimario,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildMetrica(
                  'Pendientes',
                  '${r.pedidosPendientes}',
                  const Color(0xFFE65100),
                ),
              ),
            ],
          ),
          if (r.totalPendiente > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFE65100).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    color: const Color(0xFFE65100),
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Bs. ${r.totalPendiente.toStringAsFixed(2)} en pagos pendientes',
                    style: GoogleFonts.dmSans(
                      color: const Color(0xFFE65100),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _buildMetrica(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.firaCode(
              color: color,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.dmSans(color: _textMuted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildTransaccionesList() {
    final inicioHoy = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    return StreamBuilder<List<FlujoTransaccion>>(
      stream: _flujoService.getTransaccionesEnVivo(_socioId, inicioHoy),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _colorPrimario),
          );
        }
        final transacciones = snapshot.data ?? [];
        if (transacciones.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.receipt_long_rounded,
                  color: _textMuted.withValues(alpha: 0.3),
                  size: 40,
                ),
                const SizedBox(height: 12),
                Text(
                  'Sin transacciones hoy',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 14),
                ),
              ],
            ),
          );
        }
        return Column(
          children: transacciones.asMap().entries.map((entry) {
            final i = entry.key;
            final t = entry.value;
            return _buildTransactionCard(t)
                .animate()
                .fadeIn(delay: Duration(milliseconds: i * 50))
                .slideX(begin: 0.05);
          }).toList(),
        );
      },
    );
  }

  Widget _buildTransactionCard(FlujoTransaccion t) {
    final esPagado = {
      'entregado',
      'finalizado',
      'pagoConfirmado',
      'procesadoEnCaja',
    }.contains(t.estado);
    final colorEstado = esPagado ? _colorPrimario : const Color(0xFFE65100);
    final iconoPago = _iconoMetodoPago(t.metodoPago);

    return GestureDetector(
      onTap: () => _verDetallePedido(t.pedidoId),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _border),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colorEstado.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconoPago, color: colorEstado, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        t.codigo,
                        style: GoogleFonts.firaCode(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: _textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorEstado.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          t.estadoNombre,
                          style: GoogleFonts.dmSans(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: colorEstado,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.clienteNombre,
                    style: GoogleFonts.dmSans(fontSize: 12, color: _textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${DateFormat('HH:mm').format(t.fecha)} · ${t.tipo} · ${t.cantidadItems} items',
                    style: GoogleFonts.dmSans(
                      fontSize: 11,
                      color: _textMuted.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'Bs. ${t.totalBs.toStringAsFixed(2)}',
              style: GoogleFonts.firaCode(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistorial() {
    return FutureBuilder<List<CajaApertura>>(
      future: _flujoService.getHistorialCajas(_socioId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _colorPrimario),
          );
        }
        final cajas = snapshot.data ?? [];
        if (cajas.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.history_rounded,
                  color: _textMuted.withValues(alpha: 0.3),
                  size: 40,
                ),
                const SizedBox(height: 12),
                Text(
                  'Sin historial de cajas',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 14),
                ),
              ],
            ),
          );
        }
        return Column(
          children: cajas.map((c) => _buildHistorialCard(c)).toList(),
        );
      },
    );
  }

  Widget _buildHistorialCard(CajaApertura c) {
    final esAbierta = c.estado == 'abierta';
    final colorEstado = esAbierta ? _colorPrimario : _textMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: colorEstado,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                DateFormat('dd/MM/yyyy').format(c.fechaApertura),
                style: GoogleFonts.firaCode(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colorEstado.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  esAbierta ? 'ABIERTA' : 'CERRADA',
                  style: GoogleFonts.dmSans(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: colorEstado,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                DateFormat('HH:mm').format(c.fechaApertura),
                style: GoogleFonts.dmSans(fontSize: 11, color: _textMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _buildMiniMetrica(
                'Inicial',
                'Bs. ${c.saldoInicialBs.toStringAsFixed(2)}',
              ),
              const SizedBox(width: 8),
              _buildMiniMetrica(
                'Ventas',
                'Bs. ${(c.totalVentasBs ?? 0).toStringAsFixed(2)}',
              ),
              const SizedBox(width: 8),
              _buildMiniMetrica(
                'Esperado',
                'Bs. ${c.saldoEsperadoBs.toStringAsFixed(2)}',
              ),
              if (c.diferenciaBs != null) ...[
                const SizedBox(width: 8),
                _buildMiniMetrica(
                  'Diferencia',
                  'Bs. ${c.diferenciaBs!.toStringAsFixed(2)}',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetrica(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.firaCode(
                color: _textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.dmSans(color: _textMuted, fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconoMetodoPago(String metodo) {
    switch (metodo) {
      case 'efectivo':
        return Icons.attach_money_rounded;
      case 'pago_movil':
        return Icons.phone_android_rounded;
      case 'transferencia':
        return Icons.account_balance_rounded;
      case 'punto':
        return Icons.point_of_sale_rounded;
      case 'zelle':
        return Icons.currency_bitcoin_rounded;
      default:
        return Icons.payment_rounded;
    }
  }

  void _verDetallePedido(String pedidoId) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _DetallePedidoPage(pedidoId: pedidoId)),
    );
  }
}

class _DetallePedidoPage extends StatelessWidget {
  final String pedidoId;
  const _DetallePedidoPage({required this.pedidoId});

  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _textPrimary = Color(0xFF0F172A);
  static const _textMuted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);
  static const _colorPrimario = Color(0xFF2E7D32);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: _textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Detalle del Pedido',
          style: GoogleFonts.philosopher(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: _textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('pedidos')
            .doc(pedidoId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _colorPrimario),
            );
          }
          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) {
            return Center(
              child: Text(
                'Pedido no encontrado',
                style: GoogleFonts.dmSans(color: _textMuted),
              ),
            );
          }

          final codigo = data['codigo'] ?? '';
          final cliente = data['cliente_nombre'] ?? '';
          final cedula = data['cliente_cedula'] ?? '';
          final metodo = data['metodo_pago'] ?? '';
          final metodoNombre = switch (metodo) {
            'transferencia' => 'Transferencia / Pago Móvil',
            'efectivo' => 'Efectivo',
            'punto' => 'Punto al retirar en sede',
            'cashea' => 'Cashea',
            _ => 'No especificado',
          };
          final total = (data['total_final_bs'] ?? data['total_bs'] ?? 0)
              .toDouble();
          final subtotal = (data['subtotal_bs'] ?? 0).toDouble();
          final delivery = (data['delivery_costo_usd'] ?? 0).toDouble();
          final tipo = data['tipo'] ?? '';
          final sede = data['sede'] ?? '';
          final fecha = (data['fecha_creacion'] as Timestamp?)?.toDate();
          final items = (data['items'] as List<dynamic>?) ?? [];
          final igtf = (data['total_igtf_usd'] ?? 0).toDouble();
          final observaciones = data['observaciones'] ?? '';
          final notasCliente = data['notas_cliente'] ?? '';
          final direccion = data['cliente_direccion'] ?? '';
          final celular = data['cliente_celular'] ?? '';
          final ubicacion = data['cliente_ubicacion'] ?? '';

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            codigo,
                            style: GoogleFonts.firaCode(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _colorPrimario,
                            ),
                          ),
                          if (fecha != null)
                            Text(
                              DateFormat('dd/MM/yyyy HH:mm').format(fecha),
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: _textMuted,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _infoFila('Cliente', cliente),
                      _infoFila('Cédula', cedula),
                      if (celular.isNotEmpty) _infoFila('Celular', celular),
                      _infoFila('Tipo', tipo.toUpperCase()),
                      _infoFila('Sede', sede),
                       _infoFila('Método de Pago', metodoNombre),
                      if (direccion.isNotEmpty)
                        _infoFila('Dirección', direccion),
                      if (ubicacion.isNotEmpty)
                        _infoFila('Ubicación', ubicacion),
                      if (notasCliente.isNotEmpty)
                        _infoFila('Notas', notasCliente),
                      if (ubicacion.isNotEmpty || celular.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            children: [
                              if (ubicacion.isNotEmpty)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _abrirMaps(ubicacion),
                                    icon: const Icon(Icons.map_outlined, size: 18),
                                    label: const Text('Maps'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _colorPrimario,
                                      side: BorderSide(color: _border),
                                    ),
                                  ),
                                ),
                              if (ubicacion.isNotEmpty && celular.isNotEmpty)
                                const SizedBox(width: 8),
                              if (celular.isNotEmpty)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _abrirWhatsApp(celular),
                                    icon: const Icon(Icons.chat_outlined, size: 18),
                                    label: const Text('WhatsApp'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _colorPrimario,
                                      side: BorderSide(color: _border),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Productos',
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: _textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (items.isEmpty)
                        Text(
                          'Sin items',
                          style: GoogleFonts.dmSans(
                            color: _textMuted,
                            fontSize: 12,
                          ),
                        )
                      else
                        ...items.map((item) {
                          final nombre = item['producto_nombre'] ?? '';
                          final cantidad = item['cantidad'] ?? 0;
                          final precio = (item['precio'] ?? 0).toDouble();
                          final sub =
                              (item['subtotal_bs'] ??
                                      item['precio_total_bs'] ??
                                      (precio * (cantidad as num).toDouble()))
                                  .toDouble();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        nombre,
                                        style: GoogleFonts.dmSans(
                                          fontSize: 13,
                                          color: _textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'x$cantidad · Bs. ${precio.toStringAsFixed(2)} c/u',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 11,
                                          color: _textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Bs. ${sub.toStringAsFixed(2)}',
                                  style: GoogleFonts.firaCode(
                                    fontSize: 13,
                                    color: _textPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _border),
                  ),
                  child: Column(
                    children: [
                      _infoFila(
                        'Subtotal',
                        'Bs. ${subtotal.toStringAsFixed(2)}',
                      ),
                      if (delivery > 0)
                        _infoFila(
                          'Delivery',
                          'Bs. ${delivery.toStringAsFixed(2)}',
                        ),
                      if (igtf > 0)
                        _infoFila('IGTF', 'Bs. ${igtf.toStringAsFixed(2)}'),
                      const Divider(color: _border, height: 16),
                      _infoFila(
                        'TOTAL',
                        'Bs. ${total.toStringAsFixed(2)}',
                        bold: true,
                      ),
                    ],
                  ),
                ),
                if (observaciones.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Observaciones',
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _textMuted,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          observaciones,
                          style: GoogleFonts.dmSans(
                            fontSize: 13,
                            color: _textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _infoFila(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.dmSans(
                color: _textPrimary,
                fontSize: bold ? 14 : 12,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
