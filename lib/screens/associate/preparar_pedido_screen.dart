import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../constants/pedido_estados.dart';
import '../../helpers/imagen_helper.dart';
import '../../models/item_pedido.dart';
import '../../models/pedido.dart';
import '../../models/producto.dart';
import '../../services/pedido_service.dart';
import '../../services/session_service.dart';

class PrepararPedidoScreen extends StatefulWidget {
  final Pedido pedido;
  const PrepararPedidoScreen({super.key, required this.pedido});

  @override
  State<PrepararPedidoScreen> createState() => _PrepararPedidoScreenState();
}

class _PrepararItem {
  _PrepararItem(this.item)
    : estado = item.estado == ItemEstado.faltante.name
          ? ItemEstado.faltante
          : item.estado == ItemEstado.preparado.name
          ? ItemEstado.preparado
          : ItemEstado.pendiente,
      cantidadFaltante = item.cantidadPreparada > 0
          ? item.cantidad - item.cantidadPreparada
          : item.cantidad,
      motivo = item.motivoFaltante ?? '',
      propuesta = item.propuestaSustitucion;

  final ItemPedido item;
  ItemEstado estado;
  double cantidadFaltante;
  String motivo;
  Map<String, dynamic>? propuesta;
}

class _PrepararPedidoScreenState extends State<PrepararPedidoScreen> {
  static const _bg = Color(0xFFF2F7F2);
  static const _primary = Color(0xFF2E7D32);
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _border = Color(0xFFE2E8E4);

  final PedidoService _service = PedidoService();
  late final List<_PrepararItem> _items;
  String _socioId = '';
  String _socioNombre = 'Socio';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _items = widget.pedido.items.map(_PrepararItem.new).toList();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final session = SessionService();
    if (!mounted) return;
    setState(() {
      _socioId = session.socioId;
      _socioNombre = session.socioNombre.isNotEmpty
          ? session.socioNombre
          : 'Socio';
    });
  }

  int get _resueltos =>
      _items.where((i) => i.estado != ItemEstado.pendiente).length;
  double get _reembolso => _items
      .where((i) => i.estado == ItemEstado.faltante)
      .fold(0, (sum, i) => sum + i.item.precioBs * i.cantidadFaltante);
  bool get _todoResuelto =>
      _items.isNotEmpty &&
      _items.every((i) => i.estado != ItemEstado.pendiente);

  Future<void> _setEstado(int index, ItemEstado estado) async {
    if (estado == ItemEstado.faltante) {
      final result = await _faltanteDialog(index);
      if (result == null) return;
      setState(() {
        _items[index].estado = ItemEstado.faltante;
        _items[index].motivo = result.motivo;
        _items[index].cantidadFaltante = result.cantidad;
        _items[index].propuesta = null;
      });
      return;
    }

    setState(() {
      _items[index].estado = estado;
      _items[index].motivo = '';
      _items[index].cantidadFaltante = 0;
    });
  }

  Future<void> _proponerSustitucion(int index) async {
    final entry = _items[index];
    final item = entry.item;
    final docs = await FirebaseFirestore.instance
        .collection('productos')
        .where('enExistencia', isEqualTo: true)
        .limit(150)
        .get();
    if (!mounted) return;

    final opciones = <Map<String, dynamic>>[];
    for (final doc in docs.docs) {
      final data = doc.data();
      final productoId = doc.id;
      final presentaciones = data['presentaciones_catalogo'];
      final alternatives = presentaciones is List
          ? presentaciones.whereType<Map>().map(
              (e) => Map<String, dynamic>.from(e),
            )
          : const <Map<String, dynamic>>[];
      final candidates = <Map<String, dynamic>>[
        {
          'producto_id': productoId,
          'nombre': data['nombre']?.toString() ?? 'Producto',
          'precio_bs': ((data['precio'] ?? 0) as num).toDouble(),
          'imagen': data['imageUrl']?.toString() ?? '',
          'presentacion_codigo': productoId,
          'presentacion_nombre': data['unidad']?.toString() ?? 'Unidad',
        },
        ...alternatives.map(
          (presentation) => {
            'producto_id': productoId,
            'nombre': data['nombre']?.toString() ?? 'Producto',
            'precio_bs': ((data['precio'] ?? 0) as num).toDouble(),
            'imagen': presentation['imageUrl']?.toString().isNotEmpty == true
                ? presentation['imageUrl'].toString()
                : data['imageUrl']?.toString() ?? '',
            'presentacion_codigo':
                presentation['codigo']?.toString() ?? productoId,
            'presentacion_nombre':
                presentation['nombre']?.toString() ?? 'Unidad',
          },
        ),
      ];
      opciones.addAll(
        candidates.where(
          (candidate) =>
              candidate['producto_id'] != item.productoId ||
              candidate['presentacion_codigo'] != item.presentacionCodigo,
        ),
      );
    }
    if (!mounted) return;
    final seleccion = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  'Proponer reemplazo para ${item.nombre}',
                  style: GoogleFonts.dmSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: opciones.length,
                  itemBuilder: (_, i) {
                    final option = opciones[i];
                    final difference =
                        ((option['precio_bs'] as num).toDouble() -
                            item.precioBs) *
                        entry.cantidadFaltante;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: (option['imagen'] as String).isNotEmpty
                            ? NetworkImage(
                                urlImagenOptimizada(
                                  option['imagen'] as String,
                                ),
                              )
                            : null,
                        child: (option['imagen'] as String).isEmpty
                            ? const Icon(Icons.inventory_2_outlined)
                            : null,
                      ),
                      title: Text(
                        '${option['nombre']} · ${option['presentacion_nombre']}',
                      ),
                      subtitle: Text(
                        'Bs. ${(option['precio_bs'] as num).toStringAsFixed(2)} c/u · '
                        '${difference > 0
                            ? 'Diferencia cliente: Bs. ${difference.toStringAsFixed(2)}'
                            : difference < 0
                            ? 'A favor del cliente: Bs. ${(-difference).toStringAsFixed(2)}'
                            : 'Mismo precio'}',
                      ),
                      onTap: () => Navigator.pop(ctx, {
                        ...option,
                        'diferencia_total_bs': difference,
                        'cantidad': entry.cantidadFaltante,
                      }),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (seleccion != null && mounted) {
      setState(() => entry.propuesta = seleccion);
    }
  }

  Future<({String motivo, double cantidad})?> _faltanteDialog(int index) async {
    final item = _items[index].item;
    final cantidadCtrl = TextEditingController(
      text: formatearCantidad(item.cantidad),
    );
    String? motivo;

    final result = await showDialog<({String motivo, double cantidad})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final cantidad =
              double.tryParse(cantidadCtrl.text.replaceAll(',', '.')) ?? 0;
          final max = item.cantidad;
          final valida = motivo != null && cantidad > 0 && cantidad <= max;
          return AlertDialog(
            title: Text(
              'Producto faltante',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.nombre,
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w600,
                    color: _primary,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: motivo,
                  decoration: const InputDecoration(labelText: 'Motivo'),
                  items: const [
                    DropdownMenuItem(value: 'Agotado', child: Text('Agotado')),
                    DropdownMenuItem(value: 'Dañado', child: Text('Dañado')),
                    DropdownMenuItem(value: 'Vencido', child: Text('Vencido')),
                    DropdownMenuItem(value: 'Otro', child: Text('Otro')),
                  ],
                  onChanged: (value) => setDialogState(() => motivo = value),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: cantidadCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setDialogState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Cantidad faltante',
                    helperText: 'Máximo solicitado: ${item.cantidad}',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Reembolso: Bs. ${(item.precioBs * cantidad).toStringAsFixed(2)}',
                  style: GoogleFonts.firaCode(
                    fontWeight: FontWeight.w700,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: valida
                    ? () => Navigator.pop(ctx, (
                        motivo: motivo!,
                        cantidad: cantidad,
                      ))
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                ),
                child: const Text('Confirmar'),
              ),
            ],
          );
        },
      ),
    );
    cantidadCtrl.dispose();
    return result;
  }

  Future<void> _finalizar() async {
    if (_saving) return;
    if (_socioId.isEmpty) {
      _snack('No se encontró la sesión del socio.', error: true);
      return;
    }
    if (!_todoResuelto) {
      _snack('Resuelve todos los productos antes de finalizar.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final updatedItems = _items.map((entry) {
        final item = entry.item;
        item.propuestaSustitucion = entry.propuesta;
        if (entry.estado == ItemEstado.preparado) {
          item.estado = ItemEstado.preparado.name;
          item.cantidadPreparada = item.cantidad;
          item.motivoFaltante = null;
          item.montoReembolso = 0;
        } else if (entry.estado == ItemEstado.faltante) {
          item.estado = ItemEstado.faltante.name;
          item.cantidadPreparada = item.cantidad - entry.cantidadFaltante;
          item.motivoFaltante = entry.motivo;
          item.montoReembolso = item.precioBs * entry.cantidadFaltante;
        }
        return item;
      }).toList();

      // Primero persistimos los items y faltantes. La versión anterior solo
      // guardaba el encabezado de faltantes y luego confirmaba sobre datos viejos.
      await _service.guardarPreparacion(
        pedidoId: widget.pedido.id!,
        items: updatedItems,
      );

      await _service.confirmarPreparacion(
        pedidoId: widget.pedido.id!,
        socioId: _socioId,
        socioNombre: _socioNombre,
      );

      if (!mounted) return;
      _snack('Preparación finalizada. Pedido listo para facturar.');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('No se pudo finalizar: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.redAccent : _primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _itemCard(int index, _PrepararItem entry) {
    final item = entry.item;
    final color = entry.estado == ItemEstado.preparado
        ? _primary
        : entry.estado == ItemEstado.faltante
        ? Colors.red.shade600
        : _muted;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: entry.estado == ItemEstado.pendiente
              ? _border
              : color.withOpacity(.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withOpacity(.10),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: item.imagen?.isNotEmpty == true
                ? Image.network(
                    urlImagenOptimizada(item.imagen!),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(
                      entry.estado == ItemEstado.preparado
                          ? Icons.check_rounded
                          : entry.estado == ItemEstado.faltante
                          ? Icons.warning_amber_rounded
                          : Icons.inventory_2_outlined,
                      color: color,
                    ),
                  )
                : Icon(
                    entry.estado == ItemEstado.preparado
                        ? Icons.check_rounded
                        : entry.estado == ItemEstado.faltante
                        ? Icons.warning_amber_rounded
                        : Icons.inventory_2_outlined,
                    color: color,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.nombre,
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w700,
                    color: _text,
                  ),
                ),
                if (item.presentacionNombre?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Presentación pedida: ${item.presentacionNombre}',
                      style: GoogleFonts.dmSans(
                        fontSize: 11,
                        color: _primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Solicitado: ${formatearCantidad(item.cantidad)} · Bs. ${item.precioBs.toStringAsFixed(2)} c/u',
                  style: GoogleFonts.dmSans(fontSize: 12, color: _muted),
                ),
                if (entry.estado == ItemEstado.faltante)
                  Text(
                    '${entry.motivo} · Faltan ${entry.cantidadFaltante}',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (entry.estado == ItemEstado.faltante) ...[
                  const SizedBox(height: 6),
                  if (entry.propuesta != null)
                    Text(
                      'Propuesto: ${entry.propuesta!['nombre']} · ${entry.propuesta!['presentacion_nombre']} · Δ Bs. ${(entry.propuesta!['diferencia_total_bs'] as num).toStringAsFixed(2)}',
                      style: GoogleFonts.dmSans(
                        fontSize: 11,
                        color: _primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () =>
                        _proponerSustitucion(_items.indexOf(entry)),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                    label: Text(
                      entry.propuesta == null
                          ? 'Proponer reemplazo del catálogo'
                          : 'Cambiar reemplazo',
                    ),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<ItemEstado>(
            onSelected: (value) => _setEstado(index, value),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ItemEstado.pendiente,
                child: Text('Pendiente'),
              ),
              PopupMenuItem(
                value: ItemEstado.preparado,
                child: Text('Preparado'),
              ),
              PopupMenuItem(
                value: ItemEstado.faltante,
                child: Text('Faltante'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = _items.isEmpty ? 0.0 : _resueltos / _items.length;
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        foregroundColor: _text,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Preparar #${widget.pedido.codigo}',
              style: GoogleFonts.philosopher(fontWeight: FontWeight.bold),
            ),
            if (widget.pedido.clienteCedula.isNotEmpty)
              Text(
                'C.I. ${widget.pedido.clienteCedula}'
                '${((widget.pedido.clienteCelular ?? '').isNotEmpty) ? ' · Cel ${widget.pedido.clienteCelular}' : ''}',
                style: GoogleFonts.dmSans(fontSize: 11, color: _muted),
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Progreso',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.w700,
                          color: _text,
                        ),
                      ),
                      Text(
                        '$_resueltos/${_items.length}',
                        style: GoogleFonts.firaCode(
                          color: _primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(10),
                    color: _primary,
                    backgroundColor: _border,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: _items.length,
              itemBuilder: (_, index) => _itemCard(index, _items[index]),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reembolso estimado',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: _muted,
                          ),
                        ),
                        Text(
                          'Bs. ${_reembolso.toStringAsFixed(2)}',
                          style: GoogleFonts.firaCode(
                            fontWeight: FontWeight.w700,
                            color: _reembolso > 0 ? Colors.red.shade700 : _text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _finalizar,
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 15,
                      ),
                    ),
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(_saving ? 'GUARDANDO…' : 'FINALIZAR'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
