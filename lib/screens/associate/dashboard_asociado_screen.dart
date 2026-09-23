import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../models/caja_apertura.dart';
import '../../services/caja_service.dart';
import '../../services/dispositivo_service.dart';
import '../../services/notificacion_service.dart';
import '../../services/session_service.dart';
import '../shared/centro_notificaciones_screen.dart';
import 'inventario_auditoria_screen.dart';
import 'centro_pedidos_screen.dart';
import 'flujo_caja_screen.dart';
import 'reportes_auditoria_screen.dart';
import 'delivery_operativa_screen.dart';

class DashboardAsociadoScreen extends StatefulWidget {
  const DashboardAsociadoScreen({super.key});

  @override
  State<DashboardAsociadoScreen> createState() =>
      _DashboardAsociadoScreenState();
}

class _DashboardAsociadoScreenState extends State<DashboardAsociadoScreen> {
  final Color _bg = const Color(0xFFF2F7F2);
  final Color _card = Colors.white;
  final Color _textPrimary = const Color(0xFF0F172A);
  final Color _textSecondary = const Color(0x80000000);
  final Color _textMuted = const Color(0xFF737B74);
  final Color _border = const Color(0xFFE2E8E4);
  final Color _colorPrimario = const Color(0xFF2E7D32);
  final Color _accentColor = const Color(0xFF38BDF8);
  final Color _cajaColor = const Color(0xFF2E7D32);
  final Color _dangerColor = const Color(0xFFEF4444);
  final Color _deliveryColor = const Color(0xFFEF6C00);

  final CajaService _cajaService = CajaService();
  final DispositivoService _dispositivoService = DispositivoService();
  final NotificacionService _notifService = NotificacionService();

  String _nombreAsociado = 'Compañero';
  String _rolAsociado = '';
  List<String> _funciones = [];
  bool _deliveryHabilitado = false;
  bool _deliveryDisponible = false;
  String _idAsociado = '';
  String _sedeAsociado = 'Sanare';
  CajaApertura? _cajaAbierta;
  bool _cargando = true;
  Map<String, dynamic> _resumenVentas = {
    'total_ventas_bs': 0.0,
    'total_pedidos': 0,
  };

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final session = SessionService();
    _nombreAsociado = session.socioNombre.isNotEmpty
        ? session.socioNombre
        : 'Compañero';
    _rolAsociado = session.socioRol;
    _funciones = session.socioFunciones;
    _deliveryHabilitado = session.deliveryHabilitado;
    _deliveryDisponible = session.deliveryDisponible;
    _idAsociado = session.socioId;
    _sedeAsociado = session.socioSede.isNotEmpty ? session.socioSede : 'Sanare';

    if (_idAsociado.isNotEmpty) {
      _cajaAbierta = await _cajaService.getCajaAbierta(_idAsociado);
      if (_cajaAbierta != null) {
        _resumenVentas = await _cajaService.calcularTotales(_idAsociado);
      }

      _dispositivoService.registrarDispositivo(
        usuarioId: _idAsociado,
        usuarioTipo: 'socio',
        usuarioNombre: _nombreAsociado,
      );
    }

    if (mounted) setState(() => _cargando = false);
  }

  bool _tieneCaja() =>
      _funciones.contains('caja') ||
      _rolAsociado == 'caja' ||
      _rolAsociado == 'cajero';
  bool _tieneDelivery() =>
      _funciones.contains('delivery') || _rolAsociado == 'delivery';

  Future<void> _cambiarDisponibilidadDelivery(bool disponible) async {
    if (!_tieneDelivery() || !_deliveryHabilitado || _idAsociado.isEmpty)
      return;
    try {
      await FirebaseFirestore.instance
          .collection('asociados')
          .doc(_idAsociado)
          .update({
            'delivery.habilitado': true,
            'delivery.disponible': disponible,
            'delivery.ultimo_estado': disponible
                ? 'disponible'
                : 'no_disponible',
            'updated_at': FieldValue.serverTimestamp(),
          });
      await SessionService().actualizarDisponibilidadDelivery(disponible);
      if (mounted) setState(() => _deliveryDisponible = disponible);
    } catch (e) {
      _mostrarSnack(
        'No se pudo actualizar la disponibilidad: $e',
        _dangerColor,
      );
    }
  }

  Future<void> _abrirCaja() async {
    final saldoCtrl = TextEditingController();
    final obsCtrl = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _cajaColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.lock_open_rounded, color: _cajaColor, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              'Abrir Caja',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Registra el efectivo inicial que tienes en caja.',
              style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: saldoCtrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.dmSans(
                color: _textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: '0.00',
                hintStyle: TextStyle(color: _textMuted.withValues(alpha: 0.5)),
                prefixText: 'Bs. ',
                prefixStyle: GoogleFonts.dmSans(
                  color: _cajaColor,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                filled: true,
                fillColor: _bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: _border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: _cajaColor, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: obsCtrl,
              style: GoogleFonts.dmSans(color: _textPrimary, fontSize: 13),
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Observaciones (opcional)',
                hintStyle: TextStyle(color: _textMuted),
                filled: true,
                fillColor: _bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _border),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _cajaColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              if (saldoCtrl.text.isNotEmpty) Navigator.pop(ctx, true);
            },
            child: Text(
              'Abrir',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (result == true) {
      try {
        String? token;
        try {
          final settings = await FirebaseMessaging.instance.requestPermission();
          if (settings.authorizationStatus == AuthorizationStatus.authorized) {
            token = await FirebaseMessaging.instance.getToken();
          }
        } catch (_) {}

        await _cajaService.abrirCaja(
          socioId: _idAsociado,
          socioNombre: _nombreAsociado,
          sede: _sedeAsociado,
          saldoInicialBs: double.parse(saldoCtrl.text.replaceAll(',', '.')),
          observaciones: obsCtrl.text.isNotEmpty ? obsCtrl.text : null,
        );

        if (token != null) {
          await FirebaseFirestore.instance
              .collection('asociados')
              .doc(_idAsociado)
              .update({'fcm_token': token});
        }

        _mostrarSnack('Caja abierta correctamente', _cajaColor);
        _cargarDatos();
      } catch (e) {
        _mostrarSnack('Error: $e', _dangerColor);
      }
    }
  }

  Future<void> _cerrarCaja() async {
    if (_cajaAbierta == null) return;

    final saldoCtrl = TextEditingController();
    final obsCtrl = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _dangerColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.lock_rounded, color: _dangerColor, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              'Cerrar Caja',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.bold,
                color: _textPrimary,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildResumenCierre(),
            const SizedBox(height: 20),
            Text(
              'Efectivo en caja (contado):',
              style: GoogleFonts.dmSans(color: _textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: saldoCtrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.dmSans(
                color: _textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: '0.00',
                hintStyle: TextStyle(color: _textMuted.withValues(alpha: 0.5)),
                prefixText: 'Bs. ',
                prefixStyle: GoogleFonts.dmSans(
                  color: _textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                filled: true,
                fillColor: _bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: _border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: _dangerColor, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: obsCtrl,
              style: GoogleFonts.dmSans(color: _textPrimary, fontSize: 13),
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Observaciones (opcional)',
                hintStyle: TextStyle(color: _textMuted),
                filled: true,
                fillColor: _bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _border),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancelar',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _dangerColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              if (saldoCtrl.text.isNotEmpty) Navigator.pop(ctx, true);
            },
            child: Text(
              'Cerrar Caja',
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (result == true) {
      try {
        await _cajaService.cerrarCaja(
          cajaId: _cajaAbierta!.id!,
          saldoRealBs: double.parse(saldoCtrl.text.replaceAll(',', '.')),
          observaciones: obsCtrl.text.isNotEmpty ? obsCtrl.text : null,
        );

        // No marcar activo:false ni borrar fcm_token: el asociado debe
        // seguir apareciendo en la lista de login y en delivery.

        _mostrarSnack('Caja cerrada correctamente', Colors.orangeAccent);
        _cargarDatos();
      } catch (e) {
        _mostrarSnack('Error: $e', _dangerColor);
      }
    }
  }

  Widget _buildResumenCierre() {
    final saldoInicial = _cajaAbierta!.saldoInicialBs;
    final totalVentas = _resumenVentas['total_ventas_bs'] as double;
    final totalPedidos = _resumenVentas['total_pedidos'] as int;
    final saldoEsperado = saldoInicial + totalVentas;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          _buildResumenFila(
            'Saldo Inicial',
            'Bs. ${saldoInicial.toStringAsFixed(2)}',
            _textSecondary,
          ),
          const SizedBox(height: 6),
          _buildResumenFila(
            'Ventas del Día',
            '+ Bs. ${totalVentas.toStringAsFixed(2)}',
            _cajaColor,
          ),
          const SizedBox(height: 6),
          _buildResumenFila(
            'Pedidos Procesados',
            '$totalPedidos',
            _accentColor,
          ),
          Divider(color: _border, height: 20),
          _buildResumenFila(
            'Saldo Esperado',
            'Bs. ${saldoEsperado.toStringAsFixed(2)}',
            _textPrimary,
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildResumenFila(
    String label,
    String value,
    Color color, {
    bool bold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13)),
        Text(
          value,
          style: GoogleFonts.dmSans(
            color: color,
            fontSize: bold ? 16 : 14,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  void _mostrarSnack(String mensaje, Color color) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mensaje,
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Future<void> _cerrarSesionSegura() async {
    _dispositivoService.desactivarDispositivo(_idAsociado);
    await SessionService().logoutSocio();

    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/welcome', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return Scaffold(
        backgroundColor: _bg,
        body: const Center(
          child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
        ),
      );
    }

    final bool tieneCaja = _cajaAbierta != null;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _cajaColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                tieneCaja
                    ? Icons.storefront_rounded
                    : Icons.storefront_outlined,
                size: 16,
                color: _cajaColor,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              tieneCaja ? 'CAJA ABIERTA' : 'CENTRO DE OPERACIONES',
              style: GoogleFonts.dmSans(
                color: tieneCaja ? _cajaColor : _textMuted,
                fontWeight: FontWeight.bold,
                fontSize: 11,
                letterSpacing: 2,
              ),
            ),
          ],
        ),
        actions: [
          StreamBuilder<int>(
            stream: _notifService.noLeidasEnVivo(_idAsociado),
            builder: (context, snapshot) {
              final noLeidas = snapshot.data ?? 0;
              return Stack(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.notifications_rounded,
                      color: _textMuted.withValues(alpha: 0.7),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CentroNotificacionesScreen(),
                      ),
                    ),
                  ),
                  if (noLeidas > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _dangerColor,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          noLeidas > 9 ? '9+' : '$noLeidas',
                          style: GoogleFonts.dmSans(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          IconButton(
            icon: Icon(
              Icons.power_settings_new_rounded,
              color: _dangerColor.withValues(alpha: 0.7),
            ),
            onPressed: _cerrarSesionSegura,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hola, ${_nombreAsociado.split(' ')[0]}',
                style: GoogleFonts.philosopher(
                  fontSize: 38,
                  fontWeight: FontWeight.bold,
                  color: _textPrimary,
                  height: 1.1,
                ),
              ).animate().fadeIn().slideY(begin: 0.2),
              const SizedBox(height: 5),
              Text(
                tieneCaja
                    ? 'Tu caja está abierta. ¡Buena jornada!'
                    : '¿Listo para comenzar tu turno?',
                style: GoogleFonts.dmSans(fontSize: 15, color: _textMuted),
              ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.2),
              const SizedBox(height: 25),

              if (!tieneCaja && _tieneCaja())
                _buildBotonAbrirCaja().animate().fadeIn().slideX(begin: 0.1),

              if (tieneCaja) ...[
                _buildResumenCajaAbierta().animate().fadeIn().slideX(
                  begin: 0.1,
                ),
                const SizedBox(height: 20),
              ],

              _buildMonitorTelemetria()
                  .animate()
                  .fadeIn(delay: 200.ms)
                  .slideY(begin: 0.1),

              if (_tieneDelivery() && _deliveryHabilitado) ...[
                const SizedBox(height: 18),
                _buildDeliveryStatusCard().animate().fadeIn(delay: 250.ms),
              ],

              const SizedBox(height: 25),
              Text(
                'Acciones Rápidas',
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _textMuted,
                  letterSpacing: 1,
                ),
              ).animate().fadeIn(delay: 300.ms),
              const SizedBox(height: 15),

              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 15,
                crossAxisSpacing: 15,
                childAspectRatio: 1.1,
                children: [
                  if (_tieneCaja() && tieneCaja)
                    _CompactActionCard(
                      titulo: 'Centro de\nPedidos',
                      icono: Icons.receipt_long_rounded,
                      colorBase: const Color(0xFF0284C7),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CentroPedidosScreen(),
                        ),
                      ),
                    ),
                  if (_tieneCaja() && tieneCaja)
                    _CompactActionCard(
                      titulo: 'Flujo de\nCaja',
                      icono: Icons.account_balance_wallet_rounded,
                      colorBase: const Color(0xFFCA8A04),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FlujoCajaScreen(),
                        ),
                      ),
                    ),
                  if (_tieneDelivery())
                    _CompactActionCard(
                      titulo: 'Mis\nEntregas',
                      icono: Icons.delivery_dining_rounded,
                      colorBase: const Color(0xFFEF6C00),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DeliveryOperativaScreen(),
                        ),
                      ),
                    ),
                  if (!tieneCaja)
                    _CompactActionCard(
                      titulo: 'Historial\nde Caja',
                      icono: Icons.history_rounded,
                      colorBase: const Color(0xFFCA8A04),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FlujoCajaScreen(),
                        ),
                      ),
                    ),
                  _CompactActionCard(
                    titulo: 'Auditoría\nde Pasillos',
                    icono: Icons.qr_code_scanner_rounded,
                    colorBase: _colorPrimario,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const InventarioAuditoriaScreen(),
                      ),
                    ),
                  ),
                ],
              ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.1),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryStatusCard() {
    final color = _deliveryDisponible
        ? const Color(0xFF15803D)
        : _deliveryColor;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: .18)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .05),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(Icons.delivery_dining_rounded, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Servicio de Delivery',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w800,
                    color: _textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _deliveryDisponible
                      ? 'Estás disponible para recibir entregas.'
                      : 'Activa tu disponibilidad cuando estés listo.',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _deliveryDisponible,
            onChanged: _cambiarDisponibilidadDelivery,
          ),
        ],
      ),
    );
  }

  Widget _buildBotonAbrirCaja() {
    return GestureDetector(
      onTap: _abrirCaja,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _cajaColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _cajaColor.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cajaColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(Icons.lock_open_rounded, color: _cajaColor, size: 28),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ABRIR CAJA',
                  style: GoogleFonts.dmSans(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _textPrimary,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Registra tu saldo inicial para comenzar',
                  style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Icon(Icons.arrow_forward_ios_rounded, color: _cajaColor, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildResumenCajaAbierta() {
    final saldoInicial = _cajaAbierta!.saldoInicialBs;
    final totalVentas = _resumenVentas['total_ventas_bs'] as double;
    final totalPedidos = _resumenVentas['total_pedidos'] as int;
    final saldoEsperado = saldoInicial + totalVentas;
    final horaApertura = _cajaAbierta!.fechaApertura;
    final ahora = DateTime.now();
    final duracion = ahora.difference(horaApertura);
    final horas = duracion.inHours;
    final minutos = duracion.inMinutes.remainder(60);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _cajaColor.withValues(alpha: 0.2)),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _cajaColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Caja Abierta',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.bold,
                      color: _textPrimary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _cajaColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Desde ${horaApertura.hour.toString().padLeft(2, '0')}:${horaApertura.minute.toString().padLeft(2, '0')} (${horas}h ${minutos}m)',
                  style: GoogleFonts.dmSans(color: _cajaColor, fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildMetricaCaja(
                  'Ventas',
                  'Bs. ${totalVentas.toStringAsFixed(2)}',
                  _cajaColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricaCaja(
                  'Pedidos',
                  '$totalPedidos',
                  _accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricaCaja(
                  'Esperado',
                  'Bs. ${saldoEsperado.toStringAsFixed(2)}',
                  _textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _dangerColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _cerrarCaja,
              icon: const Icon(
                Icons.lock_rounded,
                color: Colors.white,
                size: 18,
              ),
              label: Text(
                'Cerrar Caja',
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricaCaja(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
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
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.dmSans(color: _textMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildMonitorTelemetria() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('auditoria_reportes')
          .where('usuario', isEqualTo: _nombreAsociado)
          .snapshots(),
      builder: (context, snapshot) {
        int pendientes = 0;
        int fallas = 0;

        if (snapshot.hasData) {
          for (var doc in snapshot.data!.docs) {
            var data = doc.data() as Map<String, dynamic>;
            if (data['estado'] == 'pendiente_revision') pendientes++;
            if (data['estado'] == 'con_fallas' || data['estado'] == 'rechequeo')
              fallas++;
          }
        }

        bool alertaRoja = fallas > 0;

        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ReportesAuditoriaScreen()),
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: alertaRoja
                  ? Colors.redAccent.withValues(alpha: 0.06)
                  : _card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: alertaRoja
                    ? Colors.redAccent.withValues(alpha: 0.3)
                    : _border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          alertaRoja
                              ? Icons.warning_amber_rounded
                              : Icons.sensors_rounded,
                          color: alertaRoja
                              ? Colors.redAccent
                              : const Color(0xFF8B5CF6),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Monitor de Reportes',
                          style: GoogleFonts.dmSans(
                            color: _textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: _textMuted,
                      size: 14,
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _border),
                        ),
                        child: Column(
                          children: [
                            Text(
                              pendientes.toString(),
                              style: GoogleFonts.firaCode(
                                color: Colors.amber.shade700,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'En Revisión',
                              style: GoogleFonts.dmSans(
                                color: _textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: alertaRoja
                              ? Colors.redAccent.withValues(alpha: 0.06)
                              : _bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: alertaRoja
                                ? Colors.redAccent.withValues(alpha: 0.2)
                                : _border,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              fallas.toString(),
                              style: GoogleFonts.firaCode(
                                color: alertaRoja
                                    ? Colors.redAccent
                                    : _textMuted,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Fallas',
                              style: GoogleFonts.dmSans(
                                color: alertaRoja
                                    ? Colors.redAccent
                                    : _textMuted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CompactActionCard extends StatelessWidget {
  final String titulo;
  final IconData icono;
  final Color colorBase;
  final VoidCallback onTap;

  const _CompactActionCard({
    required this.titulo,
    required this.icono,
    required this.colorBase,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8E4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned(
                right: -15,
                bottom: -15,
                child: Transform.rotate(
                  angle: -0.2,
                  child: Icon(
                    icono,
                    size: 90,
                    color: colorBase.withValues(alpha: 0.08),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorBase.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icono, color: colorBase, size: 24),
                    ),
                    Text(
                      titulo,
                      style: GoogleFonts.philosopher(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F172A),
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
