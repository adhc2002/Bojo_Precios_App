import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/notificacion.dart';
import '../../services/notificacion_service.dart';
import '../associate/centro_pedidos_screen.dart';

class CentroNotificacionesScreen extends StatefulWidget {
  const CentroNotificacionesScreen({super.key});

  @override
  State<CentroNotificacionesScreen> createState() =>
      _CentroNotificacionesScreenState();
}

class _CentroNotificacionesScreenState
    extends State<CentroNotificacionesScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _card = Colors.white;
  static const _tp = Color(0xFF0F172A);
  static const _tm = Color(0xFF737B74);
  static const _bd = Color(0xFFE2E8E4);
  static const _pri = Color(0xFF2E7D32);

  final NotificacionService _notifService = NotificacionService();
  String _usuarioId = '';

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    final socioId = prefs.getString('asociadoId') ?? '';
    final clienteCedula = prefs.getString('cliente_cedula') ?? '';

    if (socioId.isNotEmpty) {
      setState(() {
        _usuarioId = socioId;
      });
    } else if (clienteCedula.isNotEmpty) {
      setState(() {
        _usuarioId = clienteCedula;
      });
    }
  }

  IconData _iconoTipo(TipoNotificacion tipo) {
    switch (tipo) {
      case TipoNotificacion.nuevoPedido:
        return Icons.shopping_cart_rounded;
      case TipoNotificacion.pagoReportado:
        return Icons.receipt_long_rounded;
      case TipoNotificacion.pagoConfirmado:
        return Icons.check_circle_rounded;
      case TipoNotificacion.pagoRechazado:
        return Icons.cancel_rounded;
      case TipoNotificacion.preparando:
        return Icons.inventory_2_rounded;
      case TipoNotificacion.preparado:
        return Icons.check_rounded;
      case TipoNotificacion.faltante:
        return Icons.warning_amber_rounded;
      case TipoNotificacion.procesadoEnCaja:
        return Icons.receipt_rounded;
      case TipoNotificacion.listoParaRetiro:
        return Icons.store_rounded;
      case TipoNotificacion.asignadoADelivery:
      case TipoNotificacion.enRuta:
        return Icons.delivery_dining_rounded;
      case TipoNotificacion.entregado:
        return Icons.check_circle_outline_rounded;
      case TipoNotificacion.finalizado:
        return Icons.task_alt_rounded;
      case TipoNotificacion.cancelado:
        return Icons.cancel_outlined;
      case TipoNotificacion.general:
        return Icons.notifications_rounded;
    }
  }

  Color _colorTipo(TipoNotificacion tipo) {
    switch (tipo) {
      case TipoNotificacion.pagoConfirmado:
      case TipoNotificacion.preparado:
      case TipoNotificacion.entregado:
      case TipoNotificacion.finalizado:
        return _pri;
      case TipoNotificacion.pagoRechazado:
      case TipoNotificacion.faltante:
      case TipoNotificacion.cancelado:
        return Colors.red.shade600;
      case TipoNotificacion.nuevoPedido:
      case TipoNotificacion.pagoReportado:
        return const Color(0xFFF29B52);
      case TipoNotificacion.preparando:
      case TipoNotificacion.procesadoEnCaja:
      case TipoNotificacion.listoParaRetiro:
        return const Color(0xFF0284C7);
      case TipoNotificacion.asignadoADelivery:
      case TipoNotificacion.enRuta:
        return const Color(0xFFEF6C00);
      case TipoNotificacion.general:
        return _tm;
    }
  }

  String _tiempoRelativo(DateTime fecha) {
    final diff = DateTime.now().difference(fecha);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min';
    if (diff.inHours < 24) return '${diff.inHours}h ${diff.inMinutes % 60}m';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${fecha.day}/${fecha.month}';
  }

  @override
  Widget build(BuildContext context) {
    if (_usuarioId.isEmpty) {
      return const Scaffold(
        backgroundColor: _bg,
        body: Center(child: CircularProgressIndicator(color: _pri)),
      );
    }

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: _tp, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Notificaciones',
            style: GoogleFonts.dmSans(
                color: _tp, fontSize: 18, fontWeight: FontWeight.w600)),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () async {
              await _notifService.marcarTodasLeidas(_usuarioId);
            },
            child: Text('Leer todas',
                style: GoogleFonts.dmSans(
                    color: _pri, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: StreamBuilder<List<Notificacion>>(
        stream: _notifService.notificacionesEnVivo(_usuarioId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: _pri));
          }

          final notifs = snapshot.data ?? [];

          if (notifs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_off_rounded,
                      color: _tm.withValues(alpha: 0.4), size: 60),
                  const SizedBox(height: 16),
                  Text('Sin notificaciones',
                      style: GoogleFonts.dmSans(
                          color: _tm, fontSize: 16, fontWeight: FontWeight.w500)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: notifs.length,
            itemBuilder: (context, i) {
              final n = notifs[i];
              return _buildNotifCard(n);
            },
          );
        },
      ),
    );
  }

  Widget _buildNotifCard(Notificacion n) {
    final color = _colorTipo(n.tipo);
    final icono = _iconoTipo(n.tipo);

    return GestureDetector(
      onTap: () async {
        if (!n.leida && n.id != null) {
          await _notifService.marcarComoLeida(n.id!);
        }
        if (n.pedidoId != null && n.pedidoCodigo != null && mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CentroPedidosScreen()),
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: n.leida ? _card : color.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: n.leida ? _bd : color.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icono, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(n.titulo,
                            style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.w600,
                                color: _tp,
                                fontSize: 14)),
                      ),
                      if (!n.leida)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(n.cuerpo,
                      style: GoogleFonts.dmSans(
                          color: _tm, fontSize: 13, height: 1.3)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (n.pedidoCodigo != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: _pri.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(n.pedidoCodigo!,
                              style: GoogleFonts.firaCode(
                                  color: _pri,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(_tiempoRelativo(n.fecha),
                          style:
                              GoogleFonts.dmSans(color: _tm, fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 250.ms, delay: Duration(milliseconds: 40 * 0));
  }
}
