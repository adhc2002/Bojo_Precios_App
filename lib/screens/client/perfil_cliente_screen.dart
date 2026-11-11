import 'package:flutter/material.dart';
import '../../helpers/imagen_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/session_service.dart';
import 'editar_perfil_cliente_screen.dart';
import 'login_cliente_screen.dart';

class PerfilClienteScreen extends StatefulWidget {
  /// Callback para volver cuando esta pantalla se muestra como una pestaña
  /// dentro de WelcomeScreen. En ese caso NO debemos hacer Navigator.pop(),
  /// porque PerfilClienteScreen no fue empujada como una ruta independiente.
  final VoidCallback? onBack;

  const PerfilClienteScreen({super.key, this.onBack});

  @override
  State<PerfilClienteScreen> createState() => _PerfilClienteScreenState();
}

class _PerfilClienteScreenState extends State<PerfilClienteScreen> {
  static const Color _bg = Color(0xFFF2F7F2);
  static const Color _card = Colors.white;
  static const Color _ink = Color(0xFF0F172A);
  static const Color _inkSoft = Color(0xFF64748B);
  static const Color _green = Color(0xFF2E7D32);
  static const Color _orange = Color(0xFFEF6C00);

  String _cedula = '';
  String _nombre = '';
  String _celular = '';
  String _email = '';
  String _direccion = '';
  String _referencia = '';
  String _zonaNombre = '';
  String _ubicacionLink = '';
  String _usuario = '';
  String _fotoPerfil = '';
  String _zona = '';
  bool _zonaPendiente = false;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargarPerfil();
  }

  Future<void> _cargarPerfil() async {
    final session = SessionService();
    final cedula = session.clienteCedula;

    if (cedula.isEmpty) {
      setState(() => _cargando = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('clientes_app')
          .doc(cedula)
          .get()
          .timeout(const Duration(seconds: 8));

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        setState(() {
          _cedula = cedula;
          _nombre = data['nombre'] ?? '';
          _celular = data['celular'] ?? '';
          _email = data['email'] ?? '';
          _direccion = data['direccion'] ?? '';
          _referencia = data['referencia_entrega'] ?? '';
          _zonaNombre = data['zona_nombre'] ?? '';
          _ubicacionLink = data['ubicacion_link'] ?? '';
          _usuario = data['usuario'] ?? '';
          _fotoPerfil = data['foto_perfil_url'] ?? '';
          _zona = data['zona_nombre'] ?? '';
          _zonaPendiente = data['zona_pendiente_revision'] == true;
          _cargando = false;
        });
      } else {
        setState(() {
          _cedula = cedula;
          _nombre = session.clienteNombre;
          _cargando = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando perfil: $e');
      setState(() {
        _cedula = cedula;
        _nombre = session.clienteNombre;
        _cargando = false;
      });
    }
  }

  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: _card,
        child: Container(
          padding: const EdgeInsets.all(28),
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: _orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.logout_rounded, color: _orange, size: 26),
              ),
              const SizedBox(height: 16),
              Text(
                'Cerrar sesión',
                style: GoogleFonts.philosopher(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '¿Estás seguro de que deseas\nsalir de tu cuenta?',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  color: _inkSoft,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, false),
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'CANCELAR',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: _inkSoft,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, true),
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: _orange,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'SALIR',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmar != true) return;

    // Cerrar sesión: limpia estado y notifica listeners inmediatamente.
    // Los sign-outs de Firebase/Google se hacen en background.
    await SessionService().logoutCliente();

    // Volver a la pestaña Inicio. SessionService ya notificó a WelcomeScreen
    // (_nombreCliente = '' → reconstrucción → PerfilClienteScreen se reemplaza).
    // Llamamos onBack también para asegurar que cambie la pestaña.
    if (mounted) {
      if (widget.onBack != null) {
        widget.onBack!();
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return ColoredBox(
        color: _bg,
        child: Center(child: CircularProgressIndicator(color: _green)),
      );
    }

    if (_cedula.isEmpty) {
      return ColoredBox(
        color: _bg,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_outline_rounded, color: _inkSoft, size: 64),
              const SizedBox(height: 16),
              Text(
                'No has iniciado sesión',
                style: GoogleFonts.philosopher(
                  fontSize: 20,
                  color: _ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Inicia sesión para ver tu perfil',
                style: GoogleFonts.dmSans(color: _inkSoft),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  if (widget.onBack != null) {
                    widget.onBack!();
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LoginClienteScreen(),
                      ),
                    );
                  }
                },
                child: Text(
                  'INICIAR SESIÓN',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ColoredBox(
      color: _bg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    if (widget.onBack != null) {
                      widget.onBack!();
                    } else {
                      Navigator.maybePop(context);
                    }
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: _ink,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Mi Perfil',
                    style: GoogleFonts.philosopher(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const EditarPerfilClienteScreen(),
                      ),
                    );
                    if (result == true) _cargarPerfil();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit_rounded, color: _green, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Editar',
                          style: GoogleFonts.dmSans(
                            color: _green,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  _tarjetaEjecutivaCliente(),
                  const SizedBox(height: 18),
                  _resumenActividad(),
                  const SizedBox(height: 18),
                  _productosFavoritos(),
                  const SizedBox(height: 18),

                  // Info card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Información de entrega',
                          style: GoogleFonts.philosopher(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _infoRow(
                          Icons.phone_outlined,
                          'Celular',
                          _celular.isNotEmpty ? _celular : 'No registrado',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          Icons.email_outlined,
                          'Correo electrónico',
                          _email.isNotEmpty ? _email : 'No registrado',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          Icons.location_on_outlined,
                          'Dirección',
                          _direccion.isNotEmpty ? _direccion : 'No registrada',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          Icons.near_me_outlined,
                          'Referencia',
                          _referencia.isNotEmpty
                              ? _referencia
                              : 'No registrada',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          Icons.map_outlined,
                          'Zona',
                          _zonaNombre.isNotEmpty
                              ? _zonaPendiente
                                    ? '$_zonaNombre (pendiente de habilitación)'
                                    : _zonaNombre
                              : 'No seleccionada',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          Icons.alternate_email_rounded,
                          'Usuario',
                          _usuario.isNotEmpty ? '@$_usuario' : 'No configurado',
                        ),
                        const SizedBox(height: 12),
                        _infoRow(
                          Icons.map_outlined,
                          'Punto de entrega',
                          _ubicacionLink.isNotEmpty
                              ? 'Seleccionado en el mapa'
                              : 'No seleccionado',
                          trailing: _ubicacionLink.isNotEmpty
                              ? GestureDetector(
                                  onTap: () async {
                                    final uri = Uri.tryParse(_ubicacionLink);
                                    if (uri != null) {
                                      await launchUrl(
                                        uri,
                                        mode: LaunchMode.externalApplication,
                                      );
                                    }
                                  },
                                  child: Icon(
                                    Icons.open_in_new_rounded,
                                    color: _green,
                                    size: 18,
                                  ),
                                )
                              : null,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Cerrar sesión
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _orange,
                        side: BorderSide(color: _orange.withValues(alpha: 0.3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _cerrarSesion,
                      child: Text(
                        'CERRAR SESIÓN',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaEjecutivaCliente() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        colors: [Color(0xFF14532D), Color(0xFF2E7D32), Color(0xFF51965A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: _green.withValues(alpha: .2),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: .65),
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: _fotoPerfil.isNotEmpty
                    ? Image.network(
                        urlImagenOptimizada(_fotoPerfil),
                        width: 70,
                        height: 70,
                        fit: BoxFit.cover,
                        errorBuilder: (_, error, stack) => _avatarInicial(),
                      )
                    : _avatarInicial(),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nombre.isNotEmpty ? _nombre : 'Cliente Mi Bojó',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _usuario.isNotEmpty ? '@$_usuario' : 'Cuenta de cliente',
                    style: GoogleFonts.dmSans(
                      color: Colors.white.withValues(alpha: .84),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.verified_user_rounded,
              color: Colors.white70,
              size: 23,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Divider(color: Colors.white.withValues(alpha: .25), height: 1),
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: Colors.white70,
              size: 17,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                _zona.isNotEmpty
                    ? _zonaPendiente
                          ? '$_zona · pendiente de habilitación'
                          : _zona
                    : 'Zona de entrega por configurar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'ID $_cedula',
              style: GoogleFonts.dmSans(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _avatarInicial() => Center(
    child: Text(
      _nombre.isNotEmpty ? _nombre[0].toUpperCase() : '?',
      style: GoogleFonts.dmSans(
        color: Colors.white,
        fontSize: 30,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _resumenActividad() =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('pedidos')
            .where('cliente_cedula', isEqualTo: _cedula)
            .snapshots(),
        builder: (context, snapshot) {
          final pedidos = snapshot.data?.docs ?? const [];
          final validos = pedidos
              .where(
                (doc) => !{
                  'cancelado',
                  'pagoRechazado',
                  'borrador',
                }.contains(doc.data()['estado']?.toString()),
              )
              .toList();
          final finalizados = validos.length;
          final unidades = validos.fold<double>(0, (total, doc) {
            final items = doc.data()['items'] as List? ?? [];
            return total +
                items.fold<double>(
                  0,
                  (subtotal, raw) =>
                      subtotal +
                      ((raw is Map ? raw['cantidad'] : 0) as num? ?? 0)
                          .toDouble(),
                );
          });
          return Row(
            children: [
              Expanded(
                child: _statCard(
                  Icons.shopping_bag_outlined,
                  'COMPRAS',
                  snapshot.hasError ? '—' : '$finalizados',
                  'pedidos válidos',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  Icons.inventory_2_outlined,
                  'PRODUCTOS',
                  snapshot.hasError ? '—' : '${unidades.round()}',
                  'unidades pedidas',
                ),
              ),
            ],
          );
        },
      );

  Widget _statCard(IconData icon, String etiqueta, String valor, String pie) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE6ECE7)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .025),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: _green, size: 18),
                const SizedBox(width: 7),
                Text(
                  etiqueta,
                  style: GoogleFonts.dmSans(
                    color: _inkSoft,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Text(
              valor,
              style: GoogleFonts.dmSans(
                color: _ink,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(pie, style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 11)),
          ],
        ),
      );

  Widget
  _productosFavoritos() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance
        .collection('pedidos')
        .where('cliente_cedula', isEqualTo: _cedula)
        .snapshots(),
    builder: (context, snapshot) {
      final conteo =
          <String, ({double cantidad, String imagen, String nombre})>{};
      for (final pedido in snapshot.data?.docs ?? const []) {
        if ({
          'cancelado',
          'pagoRechazado',
          'borrador',
        }.contains(pedido.data()['estado']?.toString())) {
          continue;
        }
        for (final raw in (pedido.data()['items'] as List? ?? [])) {
          if (raw is! Map) continue;
          final nombre = raw['nombre']?.toString().trim() ?? '';
          if (nombre.isEmpty) continue;
          final key = raw['producto_id']?.toString().isNotEmpty == true
              ? raw['producto_id'].toString()
              : nombre;
          final anterior = conteo[key];
          conteo[key] = (
            cantidad:
                (anterior?.cantidad ?? 0) +
                ((raw['cantidad'] as num?)?.toDouble() ?? 0),
            imagen: anterior?.imagen.isNotEmpty == true
                ? anterior!.imagen
                : (raw['imagen']?.toString() ?? ''),
            nombre: anterior?.nombre.isNotEmpty == true
                ? anterior!.nombre
                : nombre,
          );
        }
      }
      final top = conteo.entries.toList()
        ..sort((a, b) => b.value.cantidad.compareTo(a.value.cantidad));
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE6ECE7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: _orange,
                  size: 20,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Tus productos más elegidos',
                    style: GoogleFonts.dmSans(
                      color: _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              'Basado en tus pedidos realizados',
              style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 11),
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Text(
                'No se pudo cargar el historial de compras.',
                style: GoogleFonts.dmSans(color: _inkSoft, fontSize: 12),
              )
            else if (top.isEmpty)
              Text(
                'Cuando realices pedidos, aquí aparecerán tus productos favoritos.',
                style: GoogleFonts.dmSans(
                  color: _inkSoft,
                  fontSize: 12,
                  height: 1.4,
                ),
              )
            else
              for (final entry in top.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: entry.value.imagen.isEmpty
                            ? const Icon(
                                Icons.shopping_basket_outlined,
                                color: _green,
                              )
                            : Image.network(
                                urlImagenOptimizada(entry.value.imagen),
                                fit: BoxFit.cover,
                                errorBuilder: (_, error, stack) => const Icon(
                                  Icons.shopping_basket_outlined,
                                  color: _green,
                                ),
                              ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          entry.value.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            color: _ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${entry.value.cantidad % 1 == 0 ? entry.value.cantidad.toInt() : entry.value.cantidad} uds.',
                        style: GoogleFonts.dmSans(
                          color: _green,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      );
    },
  );

  Widget _infoRow(
    IconData icon,
    String label,
    String value, {
    Widget? trailing,
  }) {
    return Row(
      children: [
        Icon(icon, color: _green, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.dmSans(fontSize: 11, color: _inkSoft),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
