import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../constants/pedido_estados.dart';
import '../../models/pedido.dart';
import '../../services/session_service.dart';
import 'pedido_detalle_screen.dart';

class MisPedidosScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const MisPedidosScreen({super.key, this.onBack});

  @override
  State<MisPedidosScreen> createState() => _MisPedidosScreenState();
}

class _MisPedidosScreenState extends State<MisPedidosScreen> {
  String _cedulaCliente = '';
  int _filtroActivo = 0;

  final Color _bg = const Color(0xFFF2F7F2);
  final Color _card = Colors.white;
  final Color _textPrimary = const Color(0xFF0F172A);
  final Color _textMuted = const Color(0xFF737B74);
  final Color _border = const Color(0xFFE2E8E4);
  final Color _colorPrimario = const Color(0xFF2E7D32);

  @override
  void initState() {
    super.initState();
    _cargarDatosCliente();
  }

  Future<void> _cargarDatosCliente() async {
    final session = SessionService();
    setState(() {
      _cedulaCliente = session.clienteCedula;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_cedulaCliente.isEmpty) {
      return Scaffold(
        backgroundColor: _bg,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shopping_bag_outlined, size: 80, color: _border),
              const SizedBox(height: 20),
              Text('Inicia sesión para ver tus pedidos',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 16)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: widget.onBack != null
            ? IconButton(
                icon: Icon(Icons.arrow_back_rounded, color: _textPrimary),
                onPressed: widget.onBack,
              )
            : null,
        title: Text('Mis Pedidos',
            style: GoogleFonts.philosopher(
                fontSize: 24, fontWeight: FontWeight.bold, color: _textPrimary)),
      ),
      body: Column(
        children: [
          _buildFiltros(),
          Expanded(child: _buildListaPedidos()),
        ],
      ),
    );
  }

  Widget _buildFiltros() {
    final filtros = ['Todos', 'Activos', 'Entregados', 'Cancelados'];
    return Container(
      height: 45,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filtros.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final activo = _filtroActivo == index;
          return GestureDetector(
            onTap: () => setState(() => _filtroActivo = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: activo ? _colorPrimario : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: activo ? _colorPrimario : _border),
              ),
              child: Center(
                child: Text(
                  filtros[index],
                  style: GoogleFonts.dmSans(
                    color: activo ? Colors.white : _textPrimary,
                    fontWeight: activo ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildListaPedidos() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('pedidos')
          .where('cliente_cedula', isEqualTo: _cedulaCliente)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Error: ${snapshot.error}',
                style: GoogleFonts.dmSans(color: Colors.redAccent)),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF2E7D32)));
        }

        var docs = snapshot.data!.docs;

        var pedidos = docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          return Pedido.fromMap({...data, 'id': doc.id});
        }).toList();

        pedidos.sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));

        pedidos = _filtrarPedidos(pedidos);

        if (pedidos.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.receipt_long_rounded, size: 80, color: _border),
                const SizedBox(height: 20),
                Text('Sin pedidos',
                    style: GoogleFonts.philosopher(
                        fontSize: 24, fontWeight: FontWeight.bold, color: _textPrimary)),
                const SizedBox(height: 8),
                Text('Tus pedidos aparecerán aquí',
                    style: GoogleFonts.dmSans(color: _textMuted)),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          physics: const BouncingScrollPhysics(),
          itemCount: pedidos.length,
          itemBuilder: (context, index) => _buildPedidoCard(pedidos[index], index),
        );
      },
    );
  }

  List<Pedido> _filtrarPedidos(List<Pedido> pedidos) {
    switch (_filtroActivo) {
      case 1: // Activos
        return pedidos.where((p) =>
            p.estado != PedidoEstado.entregado &&
            p.estado != PedidoEstado.finalizado &&
            p.estado != PedidoEstado.cancelado).toList();
      case 2: // Entregados
        return pedidos.where((p) =>
            p.estado == PedidoEstado.entregado ||
            p.estado == PedidoEstado.finalizado).toList();
      case 3: // Cancelados
        return pedidos.where((p) => p.estado == PedidoEstado.cancelado).toList();
      default:
        return pedidos;
    }
  }

  Widget _buildPedidoCard(Pedido pedido, int index) {
    final estado = pedido.estado;
    final colorEstado = _colorParaEstado(estado);
    final esActivo = estado != PedidoEstado.entregado &&
        estado != PedidoEstado.finalizado &&
        estado != PedidoEstado.cancelado;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PedidoDetalleScreen(pedidoId: pedido.id!),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: esActivo ? colorEstado.withValues(alpha: 0.2) : _border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            pedido.codigo,
                            style: GoogleFonts.firaCode(
                                fontWeight: FontWeight.bold, fontSize: 14, color: _textPrimary),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: pedido.esDelivery
                                  ? Colors.orange.withValues(alpha: 0.1)
                                  : _colorPrimario.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              pedido.esDelivery ? 'DELIVERY' : 'APARTADO',
                              style: GoogleFonts.dmSans(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: pedido.esDelivery ? Colors.orange : _colorPrimario),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${pedido.productosSolicitados} productos',
                        style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: colorEstado.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${pedido.iconoEstado} ${pedido.nombreEstado}',
                        style: GoogleFonts.dmSans(
                            color: colorEstado, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Bs. ${pedido.totalFinalBs.toStringAsFixed(2)}',
                      style: GoogleFonts.firaCode(
                          fontWeight: FontWeight.bold, fontSize: 16, color: _textPrimary),
                    ),
                  ],
                ),
              ],
            ),
            if (pedido.tieneFaltantes) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${pedido.productosFaltantes} producto(s) faltante(s) — Bs. ${pedido.totalReembolso.toStringAsFixed(2)} a reembolsar',
                  style: GoogleFonts.dmSans(color: Colors.orange.shade800, fontSize: 11),
                ),
              ),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(delay: Duration(milliseconds: 50 * (index % 10)));
  }

  Color _colorParaEstado(PedidoEstado estado) {
    switch (estado) {
      case PedidoEstado.pagoPendiente:
        return Colors.amber;
      case PedidoEstado.pagoEnVerificacion:
        return Colors.orange;
      case PedidoEstado.pagoConfirmado:
        return const Color(0xFF8B5CF6);
      case PedidoEstado.preparando:
        return const Color(0xFF0284C7);
      case PedidoEstado.preparado:
        return _colorPrimario;
      case PedidoEstado.procesadoEnCaja:
        return const Color(0xFF8B5CF6);
      case PedidoEstado.listoParaRetiro:
      case PedidoEstado.asignadoADelivery:
        return _colorPrimario;
      case PedidoEstado.enRuta:
        return const Color(0xFF0284C7);
      case PedidoEstado.entregado:
      case PedidoEstado.finalizado:
        return _colorPrimario;
      case PedidoEstado.cancelado:
      case PedidoEstado.pagoRechazado:
        return const Color(0xFFEF4444);
      default:
        return _textMuted;
    }
  }
}
