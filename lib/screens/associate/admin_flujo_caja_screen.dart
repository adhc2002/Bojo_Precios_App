import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../constants/pedido_estados.dart';

class AdminFlujoCajaScreen extends StatefulWidget {
  const AdminFlujoCajaScreen({super.key});

  @override
  State<AdminFlujoCajaScreen> createState() => _AdminFlujoCajaScreenState();
}

class _AdminFlujoCajaScreenState extends State<AdminFlujoCajaScreen> {
  static const _bg = Color(0xFFF4F7F4);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _primary = Color(0xFF1E293B);
  static const _accent = Color(0xFF0284C7);

  DateTime _selected = DateTime.now();

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('es');
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(
          context,
        ).copyWith(colorScheme: const ColorScheme.light(primary: _accent)),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _selected = picked);
  }

  DateTime? _asDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  bool _sameDay(DateTime? date) {
    if (date == null) return false;
    return date.year == _selected.year &&
        date.month == _selected.month &&
        date.day == _selected.day;
  }

  String _estado(Map<String, dynamic> data) =>
      PedidoEstados.normalizarEstadoLegacy(
        data['estado'],
        tipo: data['tipo']?.toString(),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: _text,
        title: Text(
          'Flujo de Caja',
          style: GoogleFonts.philosopher(
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_rounded, color: _accent),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // No dependemos de un campo antiguo llamado `fecha` ni de un índice
        // compuesto innecesario. Filtramos `fecha_creacion` en memoria.
        stream: FirebaseFirestore.instance.collection('pedidos').snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting)
            return const Center(
              child: CircularProgressIndicator(color: _accent),
            );
          if (snap.hasError)
            return Center(
              child: Text(
                'Error al cargar ventas:\n${snap.error}',
                textAlign: TextAlign.center,
              ),
            );

          final docs = snap.data?.docs ?? [];
          final pedidos = docs
              .map((d) => {...d.data(), 'id': d.id})
              .where(
                (d) => _sameDay(
                  _asDate(d['fecha_creacion']) ??
                      _asDate(d['fecha_actualizacion']),
                ),
              )
              .where((d) {
                final e = _estado(d);
                return e != PedidoEstado.cancelado.name &&
                    e != PedidoEstado.pagoPendiente.name &&
                    e != PedidoEstado.pagoEnVerificacion.name &&
                    e != PedidoEstado.pagoRechazado.name;
              })
              .toList();

          double totalBs = 0;
          double transferenciaBs = 0;
          double efectivoBs = 0;
          double efectivoUsd = 0;
          double puntoBs = 0;
          double deliveryBs = 0;
          for (final d in pedidos) {
            final amountBs =
                ((d['total_final_bs'] ?? d['total_bs'] ?? 0) as num).toDouble();
            final amountUsd =
                ((d['total_final_usd'] ?? d['total_usd'] ?? 0) as num)
                    .toDouble();
            totalBs += amountBs;
            final metodo = d['metodo_pago']?.toString() ?? 'transferencia';
            if (metodo == 'transferencia') {
              transferenciaBs += amountBs;
            } else if (metodo == 'efectivo') {
              if ((d['moneda_efectivo']?.toString() ?? 'bs') == 'usd') {
                efectivoUsd += amountUsd;
              } else {
                efectivoBs += amountBs;
              }
            } else if (metodo == 'punto') {
              puntoBs += amountBs;
            }
            if (d['tipo']?.toString() == TipoPedido.delivery.name) {
              deliveryBs += ((d['delivery_costo_usd'] ?? 0) as num).toDouble();
            }
          }

          return RefreshIndicator(
            onRefresh: () async {},
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _primary,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VENTAS DEL DÍA',
                        style: GoogleFonts.dmSans(
                          color: Colors.white70,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Bs. ${totalBs.toStringAsFixed(2)}',
                        style: GoogleFonts.firaCode(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${pedidos.length} pedidos · ${DateFormat('EEEE, dd MMM yyyy', 'es').format(_selected)}',
                        style: GoogleFonts.dmSans(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _stat(
                  'Transferencias',
                  'Bs. ${transferenciaBs.toStringAsFixed(2)}',
                  Icons.account_balance_outlined,
                ),
                _stat(
                  'Efectivo Bs.',
                  'Bs. ${efectivoBs.toStringAsFixed(2)}',
                  Icons.payments_outlined,
                ),
                _stat(
                  'Efectivo USD',
                  '\$${efectivoUsd.toStringAsFixed(2)}',
                  Icons.attach_money_rounded,
                ),
                _stat(
                  'Punto en sede',
                  'Bs. ${puntoBs.toStringAsFixed(2)}',
                  Icons.point_of_sale_rounded,
                ),
                _stat(
                  'Delivery cargado',
                  'Bs. ${deliveryBs.toStringAsFixed(2)}',
                  Icons.delivery_dining_outlined,
                ),
                const SizedBox(height: 10),
                Text(
                  'Detalle',
                  style: GoogleFonts.dmSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _text,
                  ),
                ),
                const SizedBox(height: 8),
                if (pedidos.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Center(
                      child: Text(
                        'No hay movimientos para esta fecha.',
                        style: GoogleFonts.dmSans(color: _muted),
                      ),
                    ),
                  )
                else
                  ...pedidos.map(_orderTile),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _stat(String title, String value, IconData icon) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: _accent.withOpacity(.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: _accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.dmSans(color: _muted, fontSize: 13),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.firaCode(
            color: _text,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  Widget _orderTile(Map<String, dynamic> d) {
    final state = _estado(d);
    final amount = ((d['total_final_bs'] ?? d['total_bs'] ?? 0) as num)
        .toDouble();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d['codigo']?.toString() ?? 'Sin código',
                  style: GoogleFonts.firaCode(
                    fontWeight: FontWeight.w700,
                    color: _text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  d['cliente_nombre']?.toString() ?? 'Cliente',
                  style: GoogleFonts.dmSans(color: _muted, fontSize: 12),
                ),
                const SizedBox(height: 5),
                Text(
                  PedidoEstados.label(state, tipo: d['tipo']?.toString()),
                  style: GoogleFonts.dmSans(
                    color: _accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            'Bs. ${amount.toStringAsFixed(2)}',
            style: GoogleFonts.firaCode(
              fontWeight: FontWeight.w700,
              color: _text,
            ),
          ),
        ],
      ),
    );
  }
}
