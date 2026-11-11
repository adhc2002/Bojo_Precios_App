import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/pedido_estados.dart';
import '../../helpers/whatsapp_helper.dart';
import '../../models/pedido.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';

class DeliveryOperativaScreen extends StatefulWidget {
  const DeliveryOperativaScreen({super.key});

  @override
  State<DeliveryOperativaScreen> createState() =>
      _DeliveryOperativaScreenState();
}

class _DeliveryOperativaScreenState extends State<DeliveryOperativaScreen>
    with SingleTickerProviderStateMixin {
  static const _bg = Color(0xFFF4F7F5);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _green = Color(0xFF15803D);
  static const _orange = Color(0xFFEA580C);
  static const _blue = Color(0xFF2563EB);
  static const _border = Color(0xFFE2E8F0);

  final _service = PedidoService();
  late final TabController _tabs;
  String _id = '';
  String _nombre = '';
  bool _ready = false;
  bool _procesando = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    final session = SessionService();
    _id = session.socioId;
    _nombre = session.socioNombre;
    _ready = _id.isNotEmpty;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String _estado(Map<String, dynamic> data) =>
      PedidoEstados.normalizarEstadoLegacy(
        data['estado'],
        tipo: data['tipo']?.toString(),
      );

  bool _esMio(Map<String, dynamic> data) {
    final a = (data['delivery_asignado_id'] ?? '').toString();
    final b = (data['repartidor_id'] ?? '').toString();
    return a == _id || b == _id;
  }

  Future<void> _aceptar(Pedido pedido) async {
    if (_procesando) return;
    setState(() => _procesando = true);
    try {
      await _service.aceptarDelivery(
        pedidoId: pedido.id!,
        usuarioId: _id,
        usuarioNombre: _nombre,
      );
      _snack('Orden aceptada. Ahora puedes confirmar la salida.');
    } catch (e) {
      _snack(_cleanError(e), error: true);
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _iniciarRuta(Pedido pedido) async {
    if (_procesando) return;
    setState(() => _procesando = true);
    try {
      await _service.iniciarRuta(
        pedidoId: pedido.id!,
        usuarioId: _id,
        usuarioNombre: _nombre,
      );
      await SessionService().actualizarDisponibilidadDelivery(false);
      _snack('Salida confirmada. Pedido en ruta.');
    } catch (e) {
      _snack(_cleanError(e), error: true);
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _entregar(Pedido pedido) async {
    final code = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar entrega'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pedido ${pedido.codigo}'),
            const SizedBox(height: 8),
            Text(
              pedido.clienteDireccion ?? '—',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Código de entrega del cliente',
                prefixIcon: Icon(Icons.verified_user_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar entrega'),
          ),
        ],
      ),
    );
    if (ok != true) {
      code.dispose();
      return;
    }

    if (_procesando) {
      code.dispose();
      return;
    }
    setState(() => _procesando = true);
    try {
      await _service.confirmarEntrega(
        pedidoId: pedido.id!,
        usuarioId: _id,
        usuarioNombre: _nombre,
        codigoVerificacion: code.text.trim(),
      );
      await SessionService().actualizarDisponibilidadDelivery(true);
      _snack('Entrega confirmada correctamente.');
    } catch (e) {
      _snack(_cleanError(e), error: true);
    } finally {
      code.dispose();
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _llegoAlDestino(Pedido pedido) async {
    if (_procesando) return;
    setState(() => _procesando = true);
    try {
      await _service.actualizarEstado(
        pedidoId: pedido.id!,
        nuevoEstado: PedidoEstado.llegoAlDestino,
        usuarioId: _id,
        usuarioNombre: _nombre,
        observaciones: 'Delivery llegó al destino.',
      );
      _snack('Has llegado. Confirma la entrega con el cliente.');
    } catch (e) {
      _snack(_cleanError(e), error: true);
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Map<String, dynamic> _dataFromPedido(Pedido pedido) {
    return {
      'estado': pedido.estado.name,
      'delivery_aceptado': pedido.repartidorId != null,
    };
  }

  String _cleanError(Object e) => e.toString().replaceFirst('Exception: ', '');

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
    if (uri == null) {
      _snack('Ubicación inválida', error: true);
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _snack('No se pudo abrir Google Maps', error: true);
    } catch (e) {
      _snack('Error abriendo Maps: ${_cleanError(e)}', error: true);
    }
  }

  Future<void> _abrirWhatsApp(String celular) async {
    final local = normalizarTelefonoWhatsApp(celular);
    if (local.isEmpty) {
      _snack('Celular inválido', error: true);
      return;
    }
    final uri = Uri.parse('https://wa.me/$local');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) _snack('No se pudo abrir WhatsApp', error: true);
    } catch (e) {
      _snack('Error abriendo WhatsApp: ${_cleanError(e)}', error: true);
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.redAccent : _green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filtrar(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    bool pendientes,
  ) {
    final result = docs.where((d) {
      final data = d.data();
      if (!_esMio(data)) return false;
      final estado = _estado(data);
      if (pendientes) {
        return estado == PedidoEstado.asignadoADelivery.name;
      }
      return estado == PedidoEstado.enRuta.name ||
          estado == PedidoEstado.llegoAlDestino.name;
    }).toList();

    result.sort((a, b) {
      final ta = a.data()['fecha_actualizacion'];
      final tb = b.data()['fecha_actualizacion'];
      DateTime date(dynamic value) {
        if (value is Timestamp) return value.toDate();
        return DateTime(2000);
      }

      return date(tb).compareTo(date(ta));
    });
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _text,
        elevation: 0,
        title: Text(
          'Mis Entregas',
          style: GoogleFonts.philosopher(
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: TabBar(
          controller: _tabs,
          labelColor: _green,
          unselectedLabelColor: _muted,
          indicatorColor: _green,
          tabs: const [
            Tab(text: 'Pendientes por aceptar'),
            Tab(text: 'En ruta'),
          ],
        ),
      ),
      body: !_ready
          ? const Center(child: Text('No hay una sesión de asociado activa.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              // Firestore no filtra resultados: la consulta debe incluir el
              // mismo filtro que exige la regla de seguridad, si no rechaza
              // toda la consulta con PERMISSION_DENIED. Se filtra por
              // repartidor_id (siempre se escribe junto a delivery_asignado_id)
              // y los estados se filtran client-side en _filtrar().
              stream: FirebaseFirestore.instance
                  .collection('pedidos')
                  .where('repartidor_id', isEqualTo: _id)
                  .limit(100)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No se pudieron cargar tus entregas.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;
                final pending = _filtrar(docs, true);
                final route = _filtrar(docs, false);

                return TabBarView(
                  controller: _tabs,
                  children: [
                    _buildListado(
                      title: 'Pendientes por aceptar',
                      subtitle: 'Órdenes asignadas que todavía debes coger.',
                      docs: pending,
                      empty: 'No tienes órdenes pendientes por aceptar.',
                      icon: Icons.mark_email_unread_outlined,
                      accent: _orange,
                    ),
                    _buildListado(
                      title: 'En ruta',
                      subtitle: 'Órdenes que ya salieron a entrega.',
                      docs: route,
                      empty: 'No tienes pedidos activos en ruta.',
                      icon: Icons.route_rounded,
                      accent: _green,
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildListado({
    required String title,
    required String subtitle,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    required String empty,
    required IconData icon,
    required Color accent,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$title · ${docs.length}',
                      style: GoogleFonts.dmSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _text,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: docs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      empty,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.dmSans(color: _muted),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: docs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _pedidoCard(docs[i]),
                ),
        ),
      ],
    );
  }

  Widget _pedidoCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final pedido = Pedido.fromMap({...data, 'id': doc.id});
    final estado = _estado(data);
    final enRuta = estado == PedidoEstado.enRuta.name;
    final aceptado = data['delivery_aceptado'] == true;
    final accent = enRuta
        ? _green
        : aceptado
        ? _blue
        : _orange;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _verPedido(pedido, data),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .035),
                blurRadius: 14,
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
                      pedido.codigo,
                      style: GoogleFonts.firaCode(
                        fontWeight: FontWeight.w900,
                        color: _text,
                      ),
                    ),
                  ),
                  _badge(
                    enRuta
                        ? 'EN RUTA'
                        : aceptado
                        ? 'ORDEN COGIDA'
                        : 'PENDIENTE',
                    accent,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                pedido.clienteNombre,
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: _text,
                ),
              ),
              const SizedBox(height: 7),
              _locationRow(Icons.location_on_outlined, pedido.clienteZona),
              const SizedBox(height: 4),
              _locationRow(Icons.home_outlined, pedido.clienteDireccion ?? '—'),
              if ((pedido.clienteUbicacion ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => _abrirMaps(pedido.clienteUbicacion.toString()),
                  child: Row(
                    children: [
                      const Icon(Icons.map_outlined, size: 14, color: _blue),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Ver ubicación en Google Maps',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: _blue,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if ((pedido.clienteCelular ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                InkWell(
                  onTap: () => _abrirWhatsApp(pedido.clienteCelular.toString()),
                  child: Row(
                    children: [
                      const Icon(Icons.chat_rounded, size: 14, color: _green),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'WhatsApp ${pedido.clienteCelular}',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: _green,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 13),
              Row(
                children: [
                  Text(
                    '${pedido.items.length} productos',
                    style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
                  ),
                  const Spacer(),
                  Text(
                    'Bs. ${pedido.totalFinalBs.toStringAsFixed(2)}',
                    style: GoogleFonts.firaCode(
                      fontWeight: FontWeight.w900,
                      color: _green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _verPedido(pedido, data),
                      icon: const Icon(Icons.visibility_outlined),
                      label: const Text('Ver pedido'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: _actionButton(pedido, aceptado, enRuta)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton(Pedido pedido, bool aceptado, bool enRuta) {
    final llego = _estado(_dataFromPedido(pedido)) == PedidoEstado.llegoAlDestino.name;
    if (llego) {
      return FilledButton.icon(
        onPressed: _procesando ? null : () => _entregar(pedido),
        icon: const Icon(Icons.check_circle_outline),
        label: const Text('Entregar'),
        style: FilledButton.styleFrom(backgroundColor: _green),
      );
    }
    if (enRuta) {
      return FilledButton.icon(
        onPressed: _procesando ? null : () => _llegoAlDestino(pedido),
        icon: const Icon(Icons.location_on_outlined),
        label: const Text('Llegué'),
        style: FilledButton.styleFrom(backgroundColor: _orange),
      );
    }
    if (!aceptado) {
      return FilledButton.icon(
        onPressed: _procesando ? null : () => _aceptar(pedido),
        icon: const Icon(Icons.back_hand_rounded),
        label: const Text('Coger orden'),
        style: FilledButton.styleFrom(backgroundColor: _orange),
      );
    }
    return FilledButton.icon(
      onPressed: _procesando ? null : () => _iniciarRuta(pedido),
      icon: const Icon(Icons.navigation_rounded),
      label: const Text('Confirmar salida'),
      style: FilledButton.styleFrom(backgroundColor: _blue),
    );
  }

  Future<void> _verPedido(Pedido pedido, Map<String, dynamic> data) async {
    final aceptado = data['delivery_aceptado'] == true;
    final enRuta = _estado(data) == PedidoEstado.enRuta.name;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: .82,
        minChildSize: .60,
        maxChildSize: .95,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pedido ${pedido.codigo}',
                      style: GoogleFonts.dmSans(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: _text,
                      ),
                    ),
                  ),
                  _badge(
                    enRuta
                        ? 'EN RUTA'
                        : aceptado
                        ? 'ORDEN COGIDA'
                        : 'PENDIENTE',
                    enRuta
                        ? _green
                        : aceptado
                        ? _blue
                        : _orange,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _detailCard(
                title: 'Cliente y entrega',
                children: [
                  _detail('Cliente', pedido.clienteNombre),
                  _detail('Cédula', pedido.clienteCedula.isEmpty ? '—' : pedido.clienteCedula),
                  if ((pedido.clienteCelular ?? '').toString().isNotEmpty)
                    _detail('Celular', pedido.clienteCelular.toString()),
                  _detail('Zona', pedido.clienteZona ?? '—'),
                  _detail('Dirección', pedido.clienteDireccion ?? '—'),
                  if ((pedido.clienteUbicacion ?? '').toString().isNotEmpty)
                    _detail('Ubicación exacta', pedido.clienteUbicacion.toString()),
                  _detail(
                    'Código de entrega',
                    pedido.codigoEntrega ?? pedido.codigoRetiro ?? '—',
                  ),
                ],
              ),
              if ((pedido.clienteUbicacion ?? '').toString().isNotEmpty ||
                  (pedido.clienteCelular ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if ((pedido.clienteUbicacion ?? '').toString().isNotEmpty)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              _abrirMaps(pedido.clienteUbicacion.toString()),
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: const Text('Google Maps'),
                          style: FilledButton.styleFrom(backgroundColor: _blue),
                        ),
                      ),
                    if ((pedido.clienteUbicacion ?? '').toString().isNotEmpty &&
                        (pedido.clienteCelular ?? '').toString().isNotEmpty)
                      const SizedBox(width: 10),
                    if ((pedido.clienteCelular ?? '').toString().isNotEmpty)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              _abrirWhatsApp(pedido.clienteCelular.toString()),
                          icon: const Icon(Icons.chat_rounded, size: 18),
                          label: const Text('WhatsApp'),
                          style: FilledButton.styleFrom(backgroundColor: _green),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _detailCard(
                title: 'Pedido',
                children: [
                  for (final item in pedido.items)
                    _detail(
                      item.nombre,
                      '${item.cantidad} × Bs. ${item.precioBs.toStringAsFixed(2)}',
                    ),
                  const Divider(height: 20),
                  _detail(
                    'Total',
                    'Bs. ${pedido.totalFinalBs.toStringAsFixed(2)}',
                    strong: true,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (!enRuta && !aceptado)
                FilledButton.icon(
                  onPressed: _procesando
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          _aceptar(pedido);
                        },
                  icon: const Icon(Icons.back_hand_rounded),
                  label: const Text('COGER ORDEN'),
                  style: FilledButton.styleFrom(backgroundColor: _orange),
                )
              else if (!enRuta && aceptado)
                FilledButton.icon(
                  onPressed: _procesando
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          _iniciarRuta(pedido);
                        },
                  icon: const Icon(Icons.navigation_rounded),
                  label: const Text('CONFIRMAR SALIDA · EN RUTA'),
                  style: FilledButton.styleFrom(backgroundColor: _blue),
                )
              else
                FilledButton.icon(
                  onPressed: _procesando
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          _entregar(pedido);
                        },
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('CONFIRMAR ENTREGA'),
                  style: FilledButton.styleFrom(backgroundColor: _green),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailCard({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w900,
              color: _text,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _detail(String label, String value, {bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
                color: strong ? _green : _text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationRow(IconData icon, String? text) {
    final value = text ?? '';
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: _muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.dmSans(fontSize: 12, color: _muted),
          ),
        ),
      ],
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.dmSans(
          fontSize: 9,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }
}
