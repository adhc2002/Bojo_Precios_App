import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
  static const _fondo = Color(0xFFF4F7F4);
  static const _verde = Color(0xFF237A3B);
  static const _tinta = Color(0xFF15251A);
  static const _muted = Color(0xFF66756A);
  static const _borde = Color(0xFFE4EBE5);

  String _cedulaCliente = '';
  int _filtroActivo = 0;
  @override
  void initState() {
    super.initState();
    _cedulaCliente = SessionService().clienteCedula;
    if (_cedulaCliente.isNotEmpty) {
      _streamPedidos = FirebaseFirestore.instance
          .collection('pedidos')
          .where('cliente_cedula', isEqualTo: _cedulaCliente)
          .snapshots();
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>? _streamPedidos;

  @override
  Widget build(BuildContext context) {
    if (_cedulaCliente.isEmpty) {
      return Scaffold(
        backgroundColor: _fondo,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _iconoVacio(Icons.lock_person_outlined),
              const SizedBox(height: 18),
              Text(
                'Inicia sesi\u00f3n para ver tus pedidos',
                style: GoogleFonts.dmSans(color: _muted, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _fondo,
      appBar: AppBar(
        backgroundColor: _fondo,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: widget.onBack == null
            ? null
            : IconButton(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_rounded, color: _tinta),
              ),
        title: Text(
          'Mis pedidos',
          style: GoogleFonts.dmSans(
            color: _tinta,
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _streamPedidos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _estadoVacio(
              Icons.cloud_off_rounded,
              'No pudimos cargar tus pedidos',
              'Revisa tu conexión e inténtalo de nuevo.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _verde),
            );
          }

          final pedidos =
              snapshot.data!.docs.map((doc) {
                  return Pedido.fromMap({...doc.data(), 'id': doc.id});
                }).toList()
                ..sort((a, b) => b.fechaCreacion.compareTo(a.fechaCreacion));

          final activos = pedidos.where(_esActivo).length;
          final completados = pedidos.where(_esCompletado).length;
          final cancelados = pedidos.where(_esCancelado).length;
          final visibles = pedidos.where(_coincideFiltro).toList();

          return Column(
            children: [
              _cabecera(pedidos.length, activos),
              _filtros(activos, completados, cancelados),
              Expanded(
                child: visibles.isEmpty
                    ? _estadoVacio(
                        _filtroActivo == 0
                            ? Icons.receipt_long_rounded
                            : Icons.filter_alt_off_rounded,
                        _filtroActivo == 0
                            ? 'A\u00fan no tienes pedidos'
                            : 'No hay pedidos en esta categor\u00eda',
                        _filtroActivo == 0
                            ? 'Cuando hagas una compra, podr\u00e1s seguirla desde aqu\u00ed.'
                            : 'Prueba con otro filtro para ver tus pedidos.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                        physics: const BouncingScrollPhysics(),
                        itemCount: visibles.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _tarjetaPedido(visibles[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cabecera(int total, int activos) => Container(
    margin: const EdgeInsets.fromLTRB(16, 2, 16, 16),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        colors: [Color(0xFF155B30), Color(0xFF33864B)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: _verde.withValues(alpha: .18),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(
            Icons.local_mall_rounded,
            color: Colors.white,
            size: 23,
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu historial de compras',
                style: GoogleFonts.dmSans(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '$total pedidos en total',
                style: GoogleFonts.dmSans(
                  color: Colors.white.withValues(alpha: .78),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .15),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                '$activos',
                style: GoogleFonts.dmSans(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              ),
              Text(
                'activos',
                style: GoogleFonts.dmSans(color: Colors.white70, fontSize: 9),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _filtros(int activos, int completados, int cancelados) {
    final filtros = [
      ('Todos', -1),
      ('En curso', activos),
      ('Completados', completados),
      ('Cancelados', cancelados),
    ];
    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: filtros.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final seleccionado = index == _filtroActivo;
          final (etiqueta, cantidad) = filtros[index];
          return InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => setState(() => _filtroActivo = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(
                color: seleccionado ? _verde : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: seleccionado ? _verde : _borde),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    etiqueta,
                    style: GoogleFonts.dmSans(
                      color: seleccionado ? Colors.white : _tinta,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (cantidad >= 0) ...[
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: seleccionado
                            ? Colors.white.withValues(alpha: .2)
                            : _fondo,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$cantidad',
                        style: GoogleFonts.dmSans(
                          color: seleccionado ? Colors.white : _muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tarjetaPedido(Pedido pedido) {
    final color = _colorEstado(pedido.estado);
    final finalizado = _esCompletado(pedido);
    final cancelado = _esCancelado(pedido);
    final elementos = pedido.items.take(3).toList();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PedidoDetalleScreen(pedidoId: pedido.id!),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borde),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF17321E).withValues(alpha: .035),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pedido.codigo,
                          style: GoogleFonts.dmSans(
                            color: _tinta,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _fecha(pedido.fechaCreacion),
                          style: GoogleFonts.dmSans(
                            color: _muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _etiquetaEstado(pedido, color),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _tipoPedido(pedido.esDelivery),
                  const SizedBox(width: 8),
                  Text(
                    '${pedido.productosSolicitados} productos',
                    style: GoogleFonts.dmSans(
                      color: _muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Bs. ${pedido.totalFinalBs.toStringAsFixed(2)}',
                    style: GoogleFonts.dmSans(
                      color: _tinta,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (elementos.isNotEmpty) ...[
                const SizedBox(height: 13),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final item in elementos)
                      Container(
                        constraints: const BoxConstraints(maxWidth: 190),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _fondo,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          item.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            color: _muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (pedido.items.length > elementos.length)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _fondo,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '+${pedido.items.length - elementos.length}',
                          style: GoogleFonts.dmSans(
                            color: _verde,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              if (pedido.tieneFaltantes) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7E8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFFAE6500),
                        size: 16,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          '${pedido.productosFaltantes} producto(s) faltante(s) · Bs. ${pedido.totalReembolso.toStringAsFixed(2)} por reembolsar',
                          style: GoogleFonts.dmSans(
                            color: const Color(0xFF875300),
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 13),
              Divider(height: 1, color: _borde),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    cancelado
                        ? Icons.cancel_outlined
                        : finalizado
                        ? Icons.check_circle_outline_rounded
                        : Icons.track_changes_rounded,
                    color: color,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    cancelado
                        ? 'Pedido cancelado'
                        : finalizado
                        ? 'Pedido completado'
                        : 'Ver seguimiento',
                    style: GoogleFonts.dmSans(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: _muted,
                    size: 13,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _etiquetaEstado(Pedido pedido, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      '${pedido.iconoEstado} ${pedido.nombreEstado}',
      style: GoogleFonts.dmSans(
        color: color,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _tipoPedido(bool delivery) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: delivery ? const Color(0xFFFFF3E8) : const Color(0xFFEDF5EF),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          delivery ? Icons.delivery_dining_rounded : Icons.storefront_rounded,
          color: delivery ? const Color(0xFFB65C12) : _verde,
          size: 13,
        ),
        const SizedBox(width: 4),
        Text(
          delivery ? 'Delivery' : 'Apartado',
          style: GoogleFonts.dmSans(
            color: delivery ? const Color(0xFF9A4C0C) : _verde,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );

  Widget _estadoVacio(IconData icono, String titulo, String mensaje) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _iconoVacio(icono),
          const SizedBox(height: 16),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(
              color: _tinta,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            mensaje,
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(color: _muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    ),
  );

  Widget _iconoVacio(IconData icono) => Container(
    width: 64,
    height: 64,
    decoration: BoxDecoration(
      color: const Color(0xFFE9F2EB),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Icon(icono, color: _verde, size: 29),
  );

  bool _esCompletado(Pedido pedido) =>
      pedido.estado == PedidoEstado.entregado ||
      pedido.estado == PedidoEstado.finalizado;

  bool _esCancelado(Pedido pedido) =>
      pedido.estado == PedidoEstado.cancelado ||
      pedido.estado == PedidoEstado.pagoRechazado;

  bool _esActivo(Pedido pedido) =>
      !_esCompletado(pedido) && !_esCancelado(pedido);

  bool _coincideFiltro(Pedido pedido) {
    switch (_filtroActivo) {
      case 1:
        return _esActivo(pedido);
      case 2:
        return _esCompletado(pedido);
      case 3:
        return _esCancelado(pedido);
      default:
        return true;
    }
  }

  Color _colorEstado(PedidoEstado estado) {
    switch (estado) {
      case PedidoEstado.pagoPendiente:
        return const Color(0xFFB77900);
      case PedidoEstado.pagoEnVerificacion:
        return const Color(0xFFB65C12);
      case PedidoEstado.pagoConfirmado:
      case PedidoEstado.procesadoEnCaja:
        return const Color(0xFF7144B5);
      case PedidoEstado.preparando:
      case PedidoEstado.enRuta:
        return const Color(0xFF087EA4);
      case PedidoEstado.preparado:
      case PedidoEstado.listoParaRetiro:
      case PedidoEstado.asignadoADelivery:
      case PedidoEstado.entregado:
      case PedidoEstado.finalizado:
        return _verde;
      case PedidoEstado.cancelado:
      case PedidoEstado.pagoRechazado:
        return const Color(0xFFB42318);
      default:
        return _muted;
    }
  }

  String _fecha(DateTime fecha) {
    final local = fecha.toLocal();
    final dia = local.day.toString().padLeft(2, '0');
    final mes = local.month.toString().padLeft(2, '0');
    return '$dia/$mes/${local.year} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
