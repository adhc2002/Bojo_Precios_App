import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../services/session_service.dart';

class LoginAsociadoScreen extends StatefulWidget {
  const LoginAsociadoScreen({super.key});

  @override
  State<LoginAsociadoScreen> createState() => _LoginAsociadoScreenState();
}

class _LoginAsociadoScreenState extends State<LoginAsociadoScreen> {
  final TextEditingController _passController = TextEditingController();
  static const _bg = Color(0xFFF2F7F2);
  static const _cardColor = Colors.white;
  static const _text = Color(0xFF0F172A);
  static const _muted = Color(0xFF737B74);
  static const _green = Color(0xFF2E7D32);
  static const _orange = Color(0xFFEF6C00);
  static const _border = Color(0xFFE2E8E4);

  String _filtroSede = 'Todas';

  List<String> _functions(Map<String, dynamic> data) {
    final raw = data['funciones'];
    if (raw is List) {
      final values = raw
          .map((e) => e.toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      if (values.isNotEmpty) return values;
    }
    final legacy = data['rol']?.toString().trim().toLowerCase();
    if (legacy == 'caja' || legacy == 'cajero') return ['caja'];
    if (legacy == 'delivery') return ['delivery'];
    return ['inventario'];
  }

  Map<String, dynamic> _delivery(Map<String, dynamic> data) {
    final raw = data['delivery'];
    final d = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final enabled =
        d['habilitado'] == true || _functions(data).contains('delivery');
    return {...d, 'habilitado': enabled, 'disponible': d['disponible'] == true};
  }

  Future<void> _entrar(DocumentSnapshot<Map<String, dynamic>> doc) async {
    final data = doc.data() ?? {};
    final activo = data['activo'] == true;
    if (!activo) {
      _snack('Este acceso está desactivado por administración.', error: true);
      return;
    }

    final clave = data['clave']?.toString() ?? '';
    final nombre = data['nombre']?.toString() ?? 'Asociado';
    final rol = data['rol']?.toString() ?? 'inventario';
    final sede = data['sede']?.toString() ?? 'Sanare';
    final functions = _functions(data);
    final delivery = _delivery(data);

    _passController.clear();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Color(0x102E7D32),
              child: Icon(Icons.person_rounded, color: _green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                nombre,
                style: GoogleFonts.dmSans(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sede: $sede', style: GoogleFonts.dmSans(color: _muted)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in functions)
                  Chip(
                    avatar: Icon(
                      f == 'delivery'
                          ? Icons.delivery_dining_rounded
                          : f == 'caja'
                          ? Icons.point_of_sale_rounded
                          : Icons.inventory_2_rounded,
                      size: 15,
                    ),
                    label: Text(
                      f == 'caja'
                          ? 'Caja'
                          : f == 'delivery'
                          ? 'Delivery'
                          : 'Inventario',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passController,
              obscureText: true,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'PIN',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onSubmitted: (_) => Navigator.pop(ctx, true),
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
            child: const Text('Ingresar'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    if (_passController.text.trim() != clave) {
      _snack('PIN incorrecto. Intenta de nuevo.', error: true);
      return;
    }

    await SessionService().loginSocio(
      id: doc.id,
      nombre: nombre,
      rol: rol,
      sede: sede,
      funciones: functions,
      deliveryHabilitado: delivery['habilitado'] == true,
      deliveryDisponible: delivery['disponible'] == true,
    );

    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/inventariador_dashboard');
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

  @override
  void dispose() {
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(25, 25, 25, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _green.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.shield_rounded,
                      color: _green,
                      size: 30,
                    ),
                  ).animate().scale(),
                  const SizedBox(height: 18),
                  Text(
                    'Portal de\nTrabajadores.',
                    style: GoogleFonts.philosopher(
                      fontSize: 38,
                      fontWeight: FontWeight.bold,
                      color: _text,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Selecciona tu perfil. Las funciones disponibles dependen de lo que administración haya habilitado.',
                    style: GoogleFonts.dmSans(color: _muted, fontSize: 14),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: _buildSedes(),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('asociados')
                    .where('activo', isEqualTo: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError)
                    return Center(
                      child: Text(
                        'No se pudo cargar el acceso.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    );
                  if (!snapshot.hasData)
                    return const Center(
                      child: CircularProgressIndicator(color: _green),
                    );
                  var docs = snapshot.data!.docs.where((d) {
                    final sede = d.data()['sede']?.toString() ?? 'Sanare';
                    return _filtroSede == 'Todas' || sede == _filtroSede;
                  }).toList();
                  docs.sort(
                    (a, b) => (a.data()['nombre'] ?? '')
                        .toString()
                        .toLowerCase()
                        .compareTo(
                          (b.data()['nombre'] ?? '').toString().toLowerCase(),
                        ),
                  );
                  if (docs.isEmpty)
                    return Center(
                      child: Text(
                        'No hay asociados activos en esta sede.',
                        style: GoogleFonts.dmSans(color: _muted),
                      ),
                    );
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 25,
                      vertical: 10,
                    ),
                    itemCount: docs.length,
                    itemBuilder: (_, i) => _card(docs[i]),
                  );
                },
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: TextButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Volver a la Tienda'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSedes() => SizedBox(
    height: 40,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final sede = ['Todas', 'Sanare', 'Bojo'][i];
        final selected = _filtroSede == sede;
        return ChoiceChip(
          label: Text(sede),
          selected: selected,
          selectedColor: _green,
          labelStyle: TextStyle(
            color: selected ? Colors.white : _text,
            fontWeight: FontWeight.w700,
          ),
          onSelected: (_) => setState(() => _filtroSede = sede),
        );
      },
    ),
  );

  Widget _card(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final functions = _functions(data);
    final delivery = _delivery(data);
    final available =
        delivery['habilitado'] == true && delivery['disponible'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _entrar(doc),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: (functions.contains('delivery') ? _orange : _green)
                    .withValues(alpha: .1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                functions.contains('delivery')
                    ? Icons.delivery_dining_rounded
                    : Icons.person_rounded,
                color: functions.contains('delivery') ? _orange : _green,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['nombre']?.toString() ?? 'Sin nombre',
                    style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.w800,
                      color: _text,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data['sede']?.toString() ?? 'Sanare',
                    style: GoogleFonts.dmSans(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      for (final f in functions)
                        _miniTag(
                          f == 'caja'
                              ? 'Caja'
                              : f == 'delivery'
                              ? 'Delivery'
                              : 'Inventario',
                          f == 'delivery' ? _orange : _green,
                        ),
                      if (functions.contains('delivery'))
                        _miniTag(
                          available ? 'Disponible' : 'No disponible',
                          available ? _green : _muted,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 17,
              color: _muted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniTag(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: GoogleFonts.dmSans(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );
}
