import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/pedido_estados.dart';
import '../../models/pedido.dart';
import '../../services/pedido_service.dart';
import '../shared/scanner_screen.dart';
import 'procesar_venta_screen.dart';

class BandejaCajaScreen extends StatefulWidget {
  const BandejaCajaScreen({super.key});

  @override
  State<BandejaCajaScreen> createState() => _BandejaCajaScreenState();
}

class _BandejaCajaScreenState extends State<BandejaCajaScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _primary = Color(0xFF2E7D32);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);

  final PedidoService _service = PedidoService();
  String _socioId = '';
  String _socioNombre = 'Cajero';
  String _filter = 'todos';
  List<Map<String, dynamic>>? _cachePedidos;

  Widget _listaPedidos(List<Map<String, dynamic>> data) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
      itemCount: data.length,
      itemBuilder: (_, i) => _card(data[i]),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _socioId = prefs.getString('asociadoId') ?? '';
      _socioNombre = prefs.getString('asociadoNombre') ?? 'Cajero';
    });
  }

  String _estado(Map<String, dynamic> data) =>
      PedidoEstados.normalizarEstadoLegacy(
        data['estado'],
        tipo: data['tipo']?.toString(),
      );

  bool _matches(Map<String, dynamic> data) {
    final estado = _estado(data);
    switch (_filter) {
      case 'por_facturar':
        return estado == PedidoEstado.preparado.name;
      case 'procesados':
        return estado == PedidoEstado.procesadoEnCaja.name;
      case 'listos':
        return estado == PedidoEstado.listoParaRetiro.name ||
            estado == PedidoEstado.asignadoADelivery.name;
      case 'ruta':
        return estado == PedidoEstado.enRuta.name ||
            estado == PedidoEstado.llegoAlDestino.name;
      case 'todos':
        return estado != PedidoEstado.entregado.name &&
            estado != PedidoEstado.finalizado.name &&
            estado != PedidoEstado.cancelado.name;
      default:
        return true;
    }
  }

  String _label(String estado, String? tipo) =>
      PedidoEstados.label(estado, tipo: tipo);

  Future<void> _escanearEntrega() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(modoInventario: false),
      ),
    );
    if (result is! String || !result.startsWith('ORDEN|')) {
      if (result != null && mounted) _snack('Código QR inválido.', error: true);
      return;
    }

    final parts = result.split('|');
    if (parts.length < 2 || parts[1].trim().isEmpty) {
      _snack('Código de pedido inválido.', error: true);
      return;
    }

    try {
      await _service.confirmarEntrega(
        pedidoId: parts[1].trim(),
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
      );
      _snack('Pedido entregado correctamente.');
    } catch (e) {
      _snack('No se pudo confirmar entrega: $e', error: true);
    }
  }

  Future<void> _iniciarRuta(Pedido pedido) async {
    try {
      await _service.iniciarRuta(
        pedidoId: pedido.id!,
        usuarioId: _socioId,
        usuarioNombre: _socioNombre,
      );
      _snack('Pedido marcado como en ruta.');
    } catch (e) {
      _snack('No se pudo iniciar ruta: $e', error: true);
    }
  }

  void _abrir(Map<String, dynamic> data) async {
    final normalized = Map<String, dynamic>.from(data);
    normalized['id'] = data['id'];
    final pedido = Pedido.fromMap(normalized);
    final estado = _estado(data);

    if (estado == PedidoEstado.preparado.name) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => ProcesarVentaScreen(pedido: pedido)),
      );
      if (result == true && mounted) setState(() {});
      return;
    }

    if (estado == PedidoEstado.asignadoADelivery.name) {
      await _confirmarSalida(pedido);
      return;
    }

    _showDetails(data);
  }

  Future<void> _confirmarSalida(Pedido pedido) async {
    if (_socioId.isEmpty) {
      _snack('No se encontró la sesión del socio.', error: true);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Iniciar ruta'),
        content: Text('¿Confirmas que ${pedido.codigo} salió a delivery?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sí, iniciar'),
          ),
        ],
      ),
    );
    if (ok == true) await _iniciarRuta(pedido);
  }

  void _showDetails(Map<String, dynamic> data) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) {
        final items = data['items'] is List ? data['items'] as List : const [];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: ListView(
              shrinkWrap: true,
              children: [
                Text(
                  data['codigo']?.toString() ?? '',
                  style: GoogleFonts.firaCode(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  data['cliente_nombre']?.toString() ?? 'Cliente',
                  style: GoogleFonts.dmSans(color: _muted),
                ),
                if ((data['cliente_cedula'] ?? '').toString().isNotEmpty)
                  Text(
                    'C.I. ${data['cliente_cedula']}',
                    style: GoogleFonts.dmSans(color: _muted, fontSize: 12),
                  ),
                if ((data['cliente_celular'] ?? '').toString().isNotEmpty)
                  Text(
                    'Cel: ${data['cliente_celular']}',
                    style: GoogleFonts.dmSans(color: _muted, fontSize: 12),
                  ),
                const SizedBox(height: 8),
                Chip(
                  label: Text(_label(_estado(data), data['tipo']?.toString())),
                ),
                const Divider(height: 24),
                ...items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item is Map ? item['nombre']?.toString() ?? '' : '',
                          ),
                        ),
                        Text('x${item is Map ? item['cantidad'] ?? 0 : 0}'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.redAccent : _primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _filterChip(String label, String value) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      selectedColor: _primary,
      labelStyle: GoogleFonts.dmSans(
        color: _filter == value ? Colors.white : _text,
        fontWeight: FontWeight.w600,
        fontSize: 12,
      ),
      onSelected: (_) => setState(() => _filter = value),
    ),
  );

  Widget _card(Map<String, dynamic> data) {
    final estado = _estado(data);
    final type = data['tipo']?.toString();
    final color = estado == 'preparado'
        ? Colors.orange
        : estado == 'procesadoEnCaja'
        ? Colors.blue
        : estado == 'listoParaRetiro'
        ? Colors.green
        : estado == 'asignadoADelivery'
        ? Colors.indigo
        : Colors.deepPurple;
    final items = data['items'] is List ? data['items'] as List : const [];
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _abrir(data),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      data['codigo']?.toString() ?? 'Sin código',
                      style: GoogleFonts.firaCode(
                        fontWeight: FontWeight.w700,
                        color: _text,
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
                      _label(estado, type),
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
                data['cliente_nombre']?.toString() ?? 'Cliente',
                style: GoogleFonts.dmSans(color: _muted),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 15, color: _muted),
                  const SizedBox(width: 5),
                  Text(
                    '${items.length} productos',
                    style: GoogleFonts.dmSans(fontSize: 12, color: _muted),
                  ),
                  const Spacer(),
                  Text(
                    'Bs. ${((data['total_final_bs'] ?? data['total_bs'] ?? 0) as num).toDouble().toStringAsFixed(2)}',
                    style: GoogleFonts.firaCode(
                      color: _primary,
                      fontWeight: FontWeight.w700,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _text,
        elevation: 0,
        title: Text(
          'Bandeja de Caja',
          style: GoogleFonts.philosopher(
            fontWeight: FontWeight.bold,
            fontSize: 23,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _escanearEntrega,
            icon: const Icon(Icons.qr_code_scanner_rounded),
            tooltip: 'Confirmar entrega',
          ),
        ],
      ),
      body: _socioId.isEmpty
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      _filterChip('Todos', 'todos'),
                      _filterChip('Por facturar', 'por_facturar'),
                      _filterChip('Procesados', 'procesados'),
                      _filterChip('Listos', 'listos'),
                      _filterChip('En ruta', 'ruta'),
                    ],
                  ),
                ),
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('pedidos')
                        .where('socio_id', isEqualTo: _socioId)
                        .snapshots(),
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting &&
                          !snap.hasData) {
                        // Mostrar cache previa si la hay (más rápido en web)
                        final previo = _cachePedidos;
                        if (previo != null && previo.isNotEmpty) {
                          return _listaPedidos(previo);
                        }
                        return const Center(
                          child: CircularProgressIndicator(color: _primary),
                        );
                      }
                      if (snap.hasError && snap.data == null)
                        return Center(
                          child: Text(
                            'Error cargando pedidos:\n${snap.error}',
                            textAlign: TextAlign.center,
                          ),
                        );
                      final data =
                          snap.data?.docs
                              .map((d) => {...d.data(), 'id': d.id})
                              .where(_matches)
                              .toList() ??
                          [];
                      data.sort((a, b) {
                        final ta = a['fecha_actualizacion'] is Timestamp
                            ? (a['fecha_actualizacion'] as Timestamp).toDate()
                            : DateTime(2000);
                        final tb = b['fecha_actualizacion'] is Timestamp
                            ? (b['fecha_actualizacion'] as Timestamp).toDate()
                            : DateTime(2000);
                        return tb.compareTo(ta);
                      });
                      _cachePedidos = data;
                      if (data.isEmpty)
                        return Center(
                          child: Text(
                            'No hay pedidos en esta vista.',
                            style: GoogleFonts.dmSans(color: _muted),
                          ),
                        );
                      return _listaPedidos(data);
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
