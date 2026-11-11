// lib/screens/admin/inventario_auditoria_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:app_bojo/screens/shared/scanner_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../helpers/imagen_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InventarioAuditoriaScreen extends StatefulWidget {
  const InventarioAuditoriaScreen({super.key});

  @override
  State<InventarioAuditoriaScreen> createState() =>
      _InventarioAuditoriaScreenState();
}

class _InventarioAuditoriaScreenState extends State<InventarioAuditoriaScreen> {
  final Color _bg = const Color(0xFFF2F7F2);
  final Color _colorPrimario = const Color(0xFF2E7D32);
  final Color _accentColor = const Color(0xFF38BDF8);
  final Color _card = Colors.white;
  final Color _textPrimary = const Color(0xFF0F172A);
  final Color _textMuted = const Color(0xFF737B74);
  final Color _border = const Color(0xFFE2E8E4);

  bool inventarioAbierto = true;
  String? pasilloActual;
  String _nombreAsociado = 'Asociado';
  final TextEditingController _pasilloCtrl = TextEditingController();

  late Stream<QuerySnapshot> _productosStream;

  // 🚀 CRONÓMETRO DE AUDITORÍA
  DateTime? _horaInicio;

  @override
  void initState() {
    super.initState();
    _cargarDatosAsociado();
    _productosStream = FirebaseFirestore.instance
        .collection('productos')
        .snapshots();
  }

  Future<void> _cargarDatosAsociado() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _nombreAsociado = prefs.getString('asociadoNombre') ?? 'Compañero';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!inventarioAbierto) return _buildPantallaEspera();
    if (pasilloActual == null) return _buildInicioAuditoriaManual();
    return _buildPantallaConteoActivo();
  }

  Widget _buildPantallaEspera() {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                        padding: const EdgeInsets.all(25),
                        decoration: BoxDecoration(
                          color: Colors.orange.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.orange.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.hourglass_empty_rounded,
                          size: 70,
                          color: Colors.orange,
                        ),
                      )
                      .animate()
                      .scale(curve: Curves.easeOutBack)
                      .shimmer(delay: 1000.ms),
                  const SizedBox(height: 30),
                  Text(
                    'Inventario Cerrado',
                    style: GoogleFonts.philosopher(
                      color: _textPrimary,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    'El administrador aún no ha cargado la base de Excel. Espera la confirmación para iniciar el conteo.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(
                      color: _textMuted,
                      fontSize: 15,
                      height: 1.5,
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

  Widget _buildInicioAuditoriaManual() {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: _textPrimary,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Text(
                    'Auditoría de Inventario',
                    style: GoogleFonts.philosopher(
                      fontWeight: FontWeight.bold,
                      color: _textPrimary,
                      fontSize: 22,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(25),
                  child: Container(
                    padding: const EdgeInsets.all(35),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: _border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                _colorPrimario.withValues(alpha: 0.5),
                                _colorPrimario.withValues(alpha: 0.1),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _colorPrimario.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Icon(
                            Icons.inventory_2_rounded,
                            size: 60,
                            color: _accentColor,
                          ),
                        ).animate().scale(
                          delay: 200.ms,
                          curve: Curves.easeOutBack,
                        ),

                        const SizedBox(height: 25),
                        Text(
                          'Módulo de Conteo',
                          style: GoogleFonts.philosopher(
                            color: _textPrimary,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Escribe el nombre del área o pasillo que vas a auditar para aislar tus registros.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.dmSans(
                            color: _textMuted,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 35),

                        TextField(
                          controller: _pasilloCtrl,
                          style: GoogleFonts.dmSans(
                            color: _accentColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            hintText: 'Ej: Pasillo 2, Nevera...',
                            hintStyle: TextStyle(color: _textMuted),
                            filled: true,
                            fillColor: _bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(color: _border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(color: _border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide(
                                color: _accentColor,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 30),
                        SizedBox(
                          width: double.infinity,
                          height: 60,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _colorPrimario,
                              foregroundColor: Colors.white,
                              elevation: 10,
                              shadowColor: _colorPrimario.withValues(
                                alpha: 0.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            ),
                            onPressed: () {
                              if (_pasilloCtrl.text.trim().isEmpty) {
                                _mostrarAviso(
                                  'Atención',
                                  'Debes ingresar el nombre del pasillo para continuar.',
                                );
                                return;
                              }
                              setState(() {
                                pasilloActual = _pasilloCtrl.text.trim();
                                _horaInicio =
                                    DateTime.now(); // 🚀 GUARDAMOS LA HORA EXACTA DE INICIO
                              });
                            },
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 24,
                            ),
                            label: Text(
                              'INICIAR AUDITORÍA',
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.2, curve: Curves.easeOut),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPantallaConteoActivo() {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: _textPrimary),
                    onPressed: () => setState(() {
                      pasilloActual = null;
                      _pasilloCtrl.clear();
                      _horaInicio = null;
                    }),
                  ),
                  Expanded(
                    child: Text(
                      pasilloActual ?? '',
                      style: GoogleFonts.philosopher(
                        color: _accentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentColor.withValues(alpha: 0.2),
                      foregroundColor: _accentColor,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _accentColor.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    onPressed: _finalizarYEnviarAdmin,
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: Text(
                      'ENVIAR',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('auditoria_temporal')
                    .where('pasillo', isEqualTo: pasilloActual)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Error de lectura: ${snapshot.error}',
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    );
                  }

                  if (!snapshot.hasData)
                    return const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF2E7D32),
                      ),
                    );

                  var productosContados = snapshot.data!.docs.where((doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    return data['estado'] == 'completado';
                  }).toList();

                  productosContados.sort((a, b) {
                    var tA =
                        (a.data() as Map<String, dynamic>)['fecha_conteo']
                            as Timestamp?;
                    var tB =
                        (b.data() as Map<String, dynamic>)['fecha_conteo']
                            as Timestamp?;
                    if (tA == null || tB == null) return 0;
                    return tB.compareTo(tA);
                  });

                  if (productosContados.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(25),
                            decoration: BoxDecoration(
                              color: _border,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 80,
                              color: _textMuted,
                            ),
                          ).animate().scale(),
                          const SizedBox(height: 20),
                          Text(
                            'Pasillo Vacío',
                            style: GoogleFonts.philosopher(
                              color: _textMuted,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Escanea o busca para agregar productos.',
                            style: GoogleFonts.dmSans(color: _textMuted),
                          ),
                        ],
                      ),
                    );
                  }

                  return GridView.builder(
                    padding: const EdgeInsets.only(
                      left: 15,
                      right: 15,
                      top: 10,
                      bottom: 100,
                    ),
                    physics: const BouncingScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.80,
                          mainAxisSpacing: 15,
                          crossAxisSpacing: 15,
                        ),
                    itemCount: productosContados.length,
                    itemBuilder: (context, index) {
                      var prod =
                          productosContados[index].data()
                              as Map<String, dynamic>;
                      String idDoc = productosContados[index].id;
                      String imagenUrl = prod['imagen'] ?? '';

                      return GestureDetector(
                        key: ValueKey(idDoc),
                        onTap: () {
                          if (prod['usuario'] == _nombreAsociado) {
                            _abrirDialogoCantidad(
                              idDoc,
                              prod['nombre'],
                              imagenUrl,
                              prod['cantidad'],
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Este producto fue auditado por ${prod['usuario']}.',
                                ),
                              ),
                            );
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: _card,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: _border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 3,
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(20),
                                  ),
                                  child: imagenUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: urlImagenOptimizada(imagenUrl),
                                          fit: BoxFit.cover,
                                        )
                                      : Container(
                                          color: _border,
                                          child: Icon(
                                            Icons.image,
                                            color: _textMuted,
                                            size: 40,
                                          ),
                                        ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        prod['nombre'],
                                        style: GoogleFonts.dmSans(
                                          color: _textPrimary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        'Por: ${prod['usuario']}',
                                        style: GoogleFonts.dmSans(
                                          color: _accentColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _colorPrimario.withValues(
                                              alpha: 0.2,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            '${prod['cantidad']} uds',
                                            style: GoogleFonts.firaCode(
                                              color: _colorPrimario,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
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
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SizedBox(
        width: MediaQuery.of(context).size.width * 0.85,
        height: 60,
        child: FloatingActionButton.extended(
          backgroundColor: _colorPrimario,
          onPressed: _abrirBuscadorDeProductos,
          elevation: 15,
          icon: const Icon(
            Icons.center_focus_weak_rounded,
            color: Colors.white,
          ),
          label: Text(
            'ESCANEAR PRODUCTO',
            style: GoogleFonts.dmSans(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
        ),
      ).animate().slideY(begin: 1, delay: 500.ms, curve: Curves.easeOutBack),
    );
  }

  // 🚀 ENVÍO DE REPORTE CON TIEMPOS
  Future<void> _finalizarYEnviarAdmin() async {
    bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Finalizar Auditoría',
          style: GoogleFonts.philosopher(
            color: _textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '¿Estás seguro de que terminaste de contar esta área? Se enviará un reporte consolidado al administrador.',
          style: GoogleFonts.dmSans(color: _textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Cancelar', style: TextStyle(color: _textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentColor,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text(
              'Sí, Enviar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      var query = await FirebaseFirestore.instance
          .collection('auditoria_temporal')
          .where('pasillo', isEqualTo: pasilloActual)
          .get();

      var docsFiltrados = query.docs.where((d) {
        var data = d.data();
        return data['usuario'] == _nombreAsociado &&
            data['estado'] == 'completado';
      }).toList();

      if (docsFiltrados.isEmpty) {
        if (mounted) {
          Navigator.pop(context);
          _mostrarAviso(
            'Área Vacía',
            'No has contado ningún producto en esta área para enviar.',
          );
        }
        return;
      }

      List<Map<String, dynamic>> itemsContados = docsFiltrados.map((d) {
        var data = d.data();
        data['id_producto'] = d.id;
        return data;
      }).toList();

      // 🚀 AGREGAMOS LA HORA DE INICIO Y DE FIN AL REPORTE
      await FirebaseFirestore.instance.collection('auditoria_reportes').add({
        'usuario': _nombreAsociado,
        'pasillo': pasilloActual,
        'hora_inicio': _horaInicio != null
            ? Timestamp.fromDate(_horaInicio!)
            : FieldValue.serverTimestamp(),
        'hora_fin': FieldValue.serverTimestamp(),
        'total_productos': itemsContados.length,
        'items': itemsContados,
        'estado': 'pendiente_revision',
      });

      var batch = FirebaseFirestore.instance.batch();
      for (var doc in docsFiltrados) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (mounted) {
        Navigator.pop(context);
        setState(() {
          pasilloActual = null;
          _pasilloCtrl.clear();
          _horaInicio = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Reporte enviado al Administrador exitosamente.',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
            ),
            backgroundColor: _colorPrimario,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _mostrarAviso('Error', 'Hubo un problema al enviar el reporte: $e');
      }
    }
  }

  void _verificarYBloquearProducto(
    BuildContext modalContext,
    String idProducto,
    String nombre,
    String imagenUrl,
  ) async {
    Navigator.pop(modalContext);

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black45,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Color(0xFF38BDF8)),
      ),
    );

    try {
      var docRef = FirebaseFirestore.instance
          .collection('auditoria_temporal')
          .doc(idProducto);
      var doc = await docRef.get();
      int cantidadYaContada = 0;

      if (doc.exists) {
        var data = doc.data()!;
        if (data['estado'] == 'contando' &&
            data['usuario'] != _nombreAsociado) {
          Navigator.pop(context);
          _mostrarAviso(
            '⚠️ Acceso Bloqueado',
            'El compañero ${data['usuario']} está contando este producto en este preciso momento.',
          );
          return;
        }
        if (data['estado'] == 'completado' &&
            data['usuario'] != _nombreAsociado) {
          Navigator.pop(context);
          _mostrarAviso(
            '✅ Ya Auditado',
            'Este producto ya fue inventariado por ${data['usuario']} con ${data['cantidad']} unidades.',
          );
          return;
        }

        if (data['usuario'] == _nombreAsociado &&
            data['estado'] == 'completado') {
          cantidadYaContada = data['cantidad'] ?? 0;
        }
      }

      await docRef.set({
        'nombre': nombre,
        'imagen': imagenUrl,
        'usuario': _nombreAsociado,
        'estado': 'contando',
        'pasillo': pasilloActual,
        'fecha_bloqueo': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        Navigator.pop(context);
        _abrirDialogoCantidad(idProducto, nombre, imagenUrl, cantidadYaContada);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      _mostrarAviso('Error', 'Problema de conexión al verificar el producto.');
    }
  }

  void _mostrarAviso(String titulo, String mensaje) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          titulo,
          style: GoogleFonts.philosopher(
            color: _textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(mensaje, style: GoogleFonts.dmSans(color: _textMuted)),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _colorPrimario,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Entendido',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _abrirBuscadorDeProductos() {
    String busquedaLocal = "";
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (BuildContext modalContext, StateSetter setModalState) {
          return FractionallySizedBox(
            heightFactor: 0.90,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(35),
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(35),
                  ),
                  border: Border(top: BorderSide(color: _border)),
                ),
                child: Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 15),
                      width: 50,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _border,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.all(25.0),
                      child: TextField(
                        style: TextStyle(color: _textPrimary),
                        onChanged: (valor) => setModalState(
                          () => busquedaLocal = valor.toLowerCase().trim(),
                        ),
                        decoration: InputDecoration(
                          hintText: 'Buscar nombre o escanear código...',
                          hintStyle: TextStyle(color: _textMuted),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: _textMuted,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              Icons.qr_code_scanner_rounded,
                              color: _colorPrimario,
                            ),
                            onPressed: () async {
                              final codigoEscaneado = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const ScannerScreen(modoInventario: true),
                                ),
                              );
                              if (codigoEscaneado != null &&
                                  codigoEscaneado is String) {
                                setModalState(
                                  () => busquedaLocal = codigoEscaneado
                                      .toLowerCase()
                                      .trim(),
                                );
                              }
                            },
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade100,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide(color: _border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide(
                              color: _colorPrimario,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),

                    Expanded(
                      child: StreamBuilder<QuerySnapshot>(
                        stream: _productosStream,
                        builder: (context, snapshot) {
                          if (!snapshot.hasData)
                            return const Center(
                              child: CircularProgressIndicator(),
                            );

                          var productosFiltrados = snapshot.data!.docs.where((
                            doc,
                          ) {
                            final data = doc.data() as Map<String, dynamic>;
                            return (data['nombre'] ?? '')
                                    .toString()
                                    .toLowerCase()
                                    .contains(busquedaLocal) ||
                                doc.id.toLowerCase().contains(busquedaLocal);
                          }).toList();

                          if (productosFiltrados.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.search_off_rounded,
                                    size: 60,
                                    color: _textMuted,
                                  ),
                                  const SizedBox(height: 15),
                                  Text(
                                    "No se encontraron productos.",
                                    style: GoogleFonts.dmSans(
                                      color: _textMuted,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }

                          return GridView.builder(
                            padding: const EdgeInsets.only(
                              left: 20,
                              right: 20,
                              bottom: 40,
                            ),
                            physics: const BouncingScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: 0.75,
                                  mainAxisSpacing: 15,
                                  crossAxisSpacing: 15,
                                ),
                            itemCount: productosFiltrados.length,
                            itemBuilder: (context, index) {
                              final doc = productosFiltrados[index];
                              final data = doc.data() as Map<String, dynamic>;

                              String nombre = data['nombre'] ?? 'Sin nombre';
                              String imagenUrl =
                                  data['imageUrl'] ?? data['imagen'] ?? '';

                              return GestureDetector(
                                onTap: () => _verificarYBloquearProducto(
                                  modalContext,
                                  doc.id,
                                  nombre,
                                  imagenUrl,
                                ),
                                child:
                                    Container(
                                      decoration: BoxDecoration(
                                        color: _card,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: _border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: ClipRRect(
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(20),
                                                  ),
                                              child: imagenUrl.isNotEmpty
                                                  ? CachedNetworkImage(
                                                      imageUrl: urlImagenOptimizada(imagenUrl),
                                                      fit: BoxFit.cover,
                                                    )
                                                  : Container(
                                                      color: _border,
                                                      child: Icon(
                                                        Icons.inventory_2,
                                                        color: _textMuted,
                                                        size: 40,
                                                      ),
                                                    ),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    nombre,
                                                    style: GoogleFonts.dmSans(
                                                      color: _textPrimary,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 13,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    'ID: ${doc.id}',
                                                    style: GoogleFonts.dmSans(
                                                      color: _accentColor,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ).animate().fadeIn().scale(
                                      delay: Duration(
                                        milliseconds: 50 * (index % 10),
                                      ),
                                    ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _abrirDialogoCantidad(
    String idProducto,
    String nombre,
    String imagenUrl,
    int cantidadPrevia,
  ) async {
    bool conteoGuardado = false;

    bool modoBulto = false;
    TextEditingController cantDirectaCtrl = TextEditingController(
      text: cantidadPrevia > 0 ? cantidadPrevia.toString() : '',
    );
    TextEditingController bultosCtrl = TextEditingController();
    TextEditingController uniPorBultoCtrl = TextEditingController();
    TextEditingController sueltasCtrl = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          void calcularTotalBultos() {
            int bultos = int.tryParse(bultosCtrl.text) ?? 0;
            int uni = int.tryParse(uniPorBultoCtrl.text) ?? 0;
            int sueltas = int.tryParse(sueltasCtrl.text) ?? 0;
            int total = (bultos * uni) + sueltas;
            cantDirectaCtrl.text = total.toString();
            setStateDialog(() {});
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            titlePadding: const EdgeInsets.only(top: 25, left: 20, right: 20),
            title: Column(
              children: [
                if (imagenUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: urlImagenOptimizada(imagenUrl),
                    height: 60,
                    fit: BoxFit.contain,
                  ),
                const SizedBox(height: 10),
                Text(
                  nombre,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.philosopher(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 15, bottom: 15),
                    decoration: BoxDecoration(
                      color: _border,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SwitchListTile(
                      title: Text(
                        '📦 Contar por Bultos',
                        style: GoogleFonts.dmSans(
                          color: Colors.orangeAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      value: modoBulto,
                      activeColor: Colors.orangeAccent,
                      onChanged: (val) {
                        setStateDialog(() {
                          modoBulto = val;
                          if (!val) {
                            bultosCtrl.clear();
                            uniPorBultoCtrl.clear();
                            sueltasCtrl.clear();
                          }
                        });
                      },
                    ),
                  ),

                  if (modoBulto) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _inputCalculadora(
                            'Bultos',
                            bultosCtrl,
                            calcularTotalBultos,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'X',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _inputCalculadora(
                            'Unid. C/U',
                            uniPorBultoCtrl,
                            calcularTotalBultos,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 15, left: 5),
                          child: Text(
                            '+',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _inputCalculadora(
                            'Unidades Sueltas',
                            sueltasCtrl,
                            calcularTotalBultos,
                          ),
                        ),
                      ],
                    ),
                    Divider(color: _border, height: 30),
                    Text(
                      'TOTAL CALCULADO',
                      style: GoogleFonts.dmSans(
                        color: _textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],

                  TextField(
                    controller: cantDirectaCtrl,
                    readOnly: modoBulto,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.firaCode(
                      color: _colorPrimario,
                      fontSize: 45,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: TextStyle(color: _textMuted),
                      border: InputBorder.none,
                    ),
                  ),
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.spaceEvenly,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'CANCELAR',
                  style: GoogleFonts.dmSans(
                    color: _textMuted,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _colorPrimario,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  int totalFinal = int.tryParse(cantDirectaCtrl.text) ?? 0;

                  if (cantDirectaCtrl.text.isNotEmpty) {
                    conteoGuardado = true;
                    await FirebaseFirestore.instance
                        .collection('auditoria_temporal')
                        .doc(idProducto)
                        .set({
                          'nombre': nombre,
                          'imagen': imagenUrl,
                          'cantidad': totalFinal,
                          'usuario': _nombreAsociado,
                          'estado': 'completado',
                          'pasillo': pasilloActual,
                          'fecha_conteo': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));
                  }
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(
                  'GUARDAR CONTEO',
                  style: GoogleFonts.dmSans(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    cantDirectaCtrl.dispose();
    bultosCtrl.dispose();
    uniPorBultoCtrl.dispose();
    sueltasCtrl.dispose();

    if (!conteoGuardado) {
      await FirebaseFirestore.instance
          .collection('auditoria_temporal')
          .doc(idProducto)
          .delete();
    }
  }

  Widget _inputCalculadora(
    String label,
    TextEditingController ctrl,
    Function onChanged,
  ) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: _textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      onChanged: (v) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: _textMuted, fontSize: 12),
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: _colorPrimario),
        ),
      ),
    );
  }
}
