// lib/screens/scanner_screen.dart

import 'dart:async';
import 'dart:convert'; 
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart'; 
import 'package:http/http.dart' as http;
import 'package:cached_network_image/cached_network_image.dart'; // <-- AGREGADO
import '../../models/producto.dart';
import 'shop/carrito_screen.dart'; 

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> with TickerProviderStateMixin {
  late MobileScannerController _cameraController;
  bool _isProcessing = false; 
  bool _isTorchOn = false;
  double _tasaDolar = 0.0;

  List<Producto> _inventarioCompleto = [];
  StreamSubscription? _suscripcionProductos;

  Color _colorPrimario = const Color(0xFF2E7D32);
  Color _colorSecundario = const Color(0xFFEF6C00);

  @override
  void initState() {
    super.initState();
    _cameraController = MobileScannerController(facing: CameraFacing.back, torchEnabled: false);
    _escucharConfiguracion();
    _obtenerTasaDolar();
    _cargarInventarioParaBuscador();
  }

  @override
  void dispose() {
    _cameraController.dispose(); 
    _suscripcionProductos?.cancel();
    super.dispose();
  }

  void _escucharConfiguracion() {
    FirebaseFirestore.instance.collection('configuracion_app').doc('principal').snapshots().listen((doc) {
      if (doc.exists && doc.data() != null) {
        var data = doc.data()!;
        if (mounted && data.containsKey('tema')) {
          setState(() {
            _colorPrimario = Color(data['tema']['color_primario'] ?? 0xFF2E7D32);
            _colorSecundario = Color(data['tema']['color_secundario'] ?? 0xFFEF6C00);
          });
        }
      }
    });
  }

  Future<void> _obtenerTasaDolar() async {
    try {
      final response = await http.get(Uri.parse('https://ve.dolarapi.com/v1/dolares/oficial'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) setState(() => _tasaDolar = (data['promedio'] ?? 0).toDouble());
      }
    } catch (_) {}
  }

  void _cargarInventarioParaBuscador() {
    _suscripcionProductos = FirebaseFirestore.instance.collection('productos').snapshots().listen((snapshot) {
      if (mounted) {
        setState(() {
          _inventarioCompleto = snapshot.docs.map((doc) {
            var data = doc.data();
            return Producto(
              id: doc.id,
              nombre: data['nombre'] ?? 'Desconocido',
              precio: (data['precio'] ?? 0).toDouble(),
              unidad: data['unidad'] ?? 'Und',
              imageUrl: data['imageUrl'] ?? '',
              categoria: data['categoria'] ?? 'OTROS',
              enExistencia: data['enExistencia'] ?? true,
              seVendePorPeso: data['seVendePorPeso'] ?? false,
              unidadesAlternas: data['unidades_alternas'] != null
              ? List<Map<String, dynamic>>.from(data['unidades_alternas']) 
              : [],
            );
          }).toList();
        });
      }
    });
  }

  Future<void> _leerQRDesdeGaleria() async {
    if (_isProcessing) return; 
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        setState(() => _isProcessing = true); 
        final BarcodeCapture? capture = await _cameraController.analyzeImage(image.path);
        if (capture == null || capture.barcodes.isEmpty) {
          _mostrarMensaje('No pudimos leer ningún código en esta foto.', esError: true);
          setState(() => _isProcessing = false); 
          return;
        }
        _buscarProductoEnFirebase(capture.barcodes.first.rawValue ?? "");
      }
    } catch (e) {
      _mostrarMensaje('No pudimos abrir la galería.', esError: true);
      setState(() => _isProcessing = false);
    }
  }

  void _buscarProductoEnFirebase(String codigoLeido) async {
    if (codigoLeido.isEmpty) return;
    
    if (codigoLeido.startsWith('[') && codigoLeido.endsWith(']')) {
      _procesarListaQR(codigoLeido);
      return;
    }

    try {
      final coleccion = FirebaseFirestore.instance.collection('productos');
      var docPrincipal = await coleccion.doc(codigoLeido).get();

      if (docPrincipal.exists) {
        Producto p = _inventarioCompleto.firstWhere((prod) => prod.id == docPrincipal.id);
        _armarYMostrarProducto(p, codigoLeido);
        return;
      }

      var queryVariante = await coleccion.where('codigos_adicionales', arrayContains: codigoLeido).limit(1).get();
      if (queryVariante.docs.isNotEmpty) {
        Producto p = _inventarioCompleto.firstWhere((prod) => prod.id == queryVariante.docs.first.id);
        _armarYMostrarProducto(p, codigoLeido);
        return;
      }

      // --- ESCUDO ANTI-SPAM DE REPORTES ---
      var queryReporte = await FirebaseFirestore.instance.collection('reportes_codigos').where('codigo', isEqualTo: codigoLeido).limit(1).get();
      
      if (queryReporte.docs.isNotEmpty) {
        _mostrarMensaje('Este código ya fue reportado y la cooperativa lo está revisando. ¡Gracias!', icono: Icons.pending_actions);
        if (mounted) setState(() => _isProcessing = false);
        return; 
      }

      _mostrarDialogoBuscadorColaborativo(codigoLeido);
    } catch (e) {
      _mostrarMensaje('Revisa tu conexión a internet.', esError: true);
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _procesarListaQR(String jsonStr) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: _colorPrimario),
              const SizedBox(height: 15),
              const Text('Recuperando tu lista...', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold, decoration: TextDecoration.none, fontSize: 14)),
            ],
          ),
        ),
      ),
    );

    try {
      List<dynamic> itemsDecodificados = json.decode(jsonStr);
      Map<String, double> carritoEscaneado = {};
      
      for (var item in itemsDecodificados) {
        String idProducto = item['id'];
        double cantidad = (item['c'] as num).toDouble();
        if (_inventarioCompleto.any((p) => p.id == idProducto)) {
          carritoEscaneado[idProducto] = cantidad;
        }
      }
      
      if (mounted) Navigator.pop(context); 

      if (carritoEscaneado.isNotEmpty) {
        if (mounted) {
          MemoriaApp.carrito = carritoEscaneado;
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => CarritoScreen(
            carritoOriginal: MemoriaApp.carrito, 
            inventarioCompleto: _inventarioCompleto,
          )));
        }
      } else {
        _mostrarMensaje('La lista escaneada no tiene productos activos.', esError: true);
        if (mounted) setState(() => _isProcessing = false);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); 
      _mostrarMensaje('Este QR no es una lista válida de Bojo.', esError: true);
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _mostrarDialogoBuscadorColaborativo(String codigo) async {
    String query = '';
    TextEditingController searchCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final resultados = _inventarioCompleto.where((p) => 
            p.enExistencia && p.nombre.toLowerCase().contains(query.toLowerCase())
          ).toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            padding: EdgeInsets.only(top: 15, left: 20, right: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 10),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(35))),
            child: Column(
              children: [
                Container(width: 50, height: 6, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
                const SizedBox(height: 20),
                const Text('Código no registrado 🕵️‍♂️', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Text('Ayúdanos a encontrar este producto en la lista para añadirlo a tu canasta.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[700], fontSize: 13, height: 1.4)),
                const SizedBox(height: 20),
                
                TextField(
                  controller: searchCtrl,
                  onChanged: (val) => setModalState(() => query = val),
                  decoration: InputDecoration(
                    hintText: 'Ej: Harina PAN, Azúcar...',
                    prefixIcon: Icon(Icons.search, color: _colorPrimario),
                    filled: true, fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: _colorPrimario, width: 2)),
                  ),
                ),
                const SizedBox(height: 15),

                Expanded(
                  child: resultados.isEmpty 
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 50, color: Colors.grey[300]),
                        const SizedBox(height: 15),
                        const Text('No encontramos nada con ese nombre.', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                      ],
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      itemCount: resultados.length,
                      itemBuilder: (context, index) {
                        final p = resultados[index];
                        return Card(
                          elevation: 0,
                          color: Colors.grey[50],
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                          child: ListTile(
                            leading: Container(
                              width: 45, height: 45,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                // --- CAMBIADO A CACHÉ ---
                                image: DecorationImage(
                                  image: CachedNetworkImageProvider(p.imageUrl.isNotEmpty ? p.imageUrl : 'https://images.unsplash.com/photo-1542838132-92c53300491e?q=80&w=300'),
                                  fit: BoxFit.cover
                                )
                              ),
                            ),
                            title: Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            subtitle: Text('Bs. ${p.precio.toStringAsFixed(2)} x ${p.unidad}', style: TextStyle(color: _colorPrimario, fontWeight: FontWeight.bold, fontSize: 11)),
                            trailing: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: _colorPrimario.withValues(alpha: 0.1), shape: BoxShape.circle),
                              child: Icon(Icons.add_shopping_cart, size: 18, color: _colorPrimario),
                            ),
                            onTap: () {
                              Navigator.pop(context); 
                              FirebaseFirestore.instance.collection('reportes_codigos').add({
                                'codigo': codigo, 
                                'producto_id': p.id,
                                'nombre_sugerido': p.nombre, 
                                'tipo': 'VINCULAR_CODIGO',
                                'fecha': FieldValue.serverTimestamp(),
                                'revisado': false
                              });
                              _armarYMostrarProducto(p, codigo);
                            },
                          ),
                        );
                      },
                  ),
                ),
                const Divider(),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context); 
                    _mostrarDialogoAporteComunitario(codigo); 
                  },
                  icon: Icon(Icons.volunteer_activism, color: _colorSecundario),
                  label: Text('No está en la lista (Aporte Comunitario)', style: TextStyle(color: _colorSecundario, fontWeight: FontWeight.bold)),
                )
              ],
            ),
          );
        }
      ),
    );
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _armarYMostrarProducto(Producto p, String code) async {
    double cantidadLlevada = MemoriaApp.carrito[p.id] ?? 0.0;
    double nuevaCantidad = p.seVendePorPeso ? 1.0 : 1.0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent, 
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          double totalAnadir = p.precio * nuevaCantidad;
          double refDolar = _tasaDolar > 0 ? totalAnadir / _tasaDolar : 0;

          return Container(
            padding: EdgeInsets.only(top: 15, left: 20, right: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 25),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(35))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 50, height: 6, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
                const SizedBox(height: 25),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 90, height: 90,
                      decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.grey[200]!)),
                      clipBehavior: Clip.hardEdge,
                      // --- CAMBIADO A CACHÉ ---
                      child: p.imageUrl.isNotEmpty ? CachedNetworkImage(
                        imageUrl: p.imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (c, u) => const Padding(padding: EdgeInsets.all(25), child: CircularProgressIndicator(strokeWidth: 3)),
                        errorWidget: (c, u, e) => Icon(Icons.eco_rounded, size: 40, color: Colors.grey[400])
                      ) : Icon(Icons.eco_rounded, size: 40, color: Colors.grey[400]), 
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.nombre, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, height: 1.1), maxLines: 2, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Text('Precio Solidario: ', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                              Text('Bs. ${p.precio.toStringAsFixed(2)}', style: TextStyle(color: _colorPrimario, fontWeight: FontWeight.w900, fontSize: 16)),
                            ],
                          ),
                          if (cantidadLlevada > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Row(
                                children: [
                                  Icon(Icons.shopping_basket_rounded, size: 14, color: _colorSecundario),
                                  const SizedBox(width: 4),
                                  Text('Ya llevas $cantidadLlevada en tu canasta', style: TextStyle(color: _colorSecundario, fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(25)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Padding(padding: EdgeInsets.only(left: 10), child: Text('¿Cuánto llevas?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87))),
                      Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0,2))]),
                        child: Row(
                          children: [
                            IconButton(icon: const Icon(Icons.remove, color: Colors.black54), onPressed: () => setModalState(() { if (nuevaCantidad > 0.5) nuevaCantidad -= p.seVendePorPeso ? 0.5 : 1.0; })),
                            Container(constraints: const BoxConstraints(minWidth: 45), alignment: Alignment.center, child: Text(p.seVendePorPeso ? nuevaCantidad.toStringAsFixed(1) : nuevaCantidad.toInt().toString(), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _colorPrimario))),
                            IconButton(icon: Icon(Icons.add, color: _colorPrimario), onPressed: () => setModalState(() => nuevaCantidad += p.seVendePorPeso ? 0.5 : 1.0)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
                
                // --- BOTONES RÁPIDOS LIGADOS AL PRODUCTO EN EL ESCÁNER ---
                const SizedBox(height: 20),
                const Center(child: Text('Agregar rápido:', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10, runSpacing: 10, alignment: WrapAlignment.center,
                  children: [
                    if (p.seVendePorPeso) ...[
                      ActionChip(
                        label: Text('+ 0.5 ${p.unidad}', style: TextStyle(fontWeight: FontWeight.bold, color: _colorPrimario)),
                        backgroundColor: _colorPrimario.withValues(alpha: 0.1), side: BorderSide(color: _colorPrimario.withValues(alpha: 0.5)),
                        onPressed: () => setModalState(() => nuevaCantidad += 0.5),
                      ),
                      ActionChip(
                        label: Text('+ 1 ${p.unidad}', style: TextStyle(fontWeight: FontWeight.bold, color: _colorPrimario)),
                        backgroundColor: _colorPrimario.withValues(alpha: 0.1), side: BorderSide(color: _colorPrimario.withValues(alpha: 0.5)),
                        onPressed: () => setModalState(() => nuevaCantidad += 1.0),
                      ),
                    ] else ...[
                      ActionChip(
                        label: Text('+ 1 ${p.unidad}', style: TextStyle(fontWeight: FontWeight.bold, color: _colorPrimario)),
                        backgroundColor: _colorPrimario.withValues(alpha: 0.1), side: BorderSide(color: _colorPrimario.withValues(alpha: 0.5)),
                        onPressed: () => setModalState(() => nuevaCantidad += 1.0),
                      ),
                      ...p.unidadesAlternas.map((ua) => ActionChip(
                        label: Text('+ 1 ${ua['nombre']} (${ua['factor']})', style: TextStyle(fontWeight: FontWeight.bold, color: _colorPrimario)),
                        backgroundColor: _colorPrimario.withValues(alpha: 0.1), side: BorderSide(color: _colorPrimario.withValues(alpha: 0.5)),
                        onPressed: () => setModalState(() => nuevaCantidad += (ua['factor'] as num).toDouble()),
                      )),
                    ]
                  ],
                ),
                
                const SizedBox(height: 25),
                SizedBox(
                  width: double.infinity, height: 65,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _colorPrimario, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), elevation: 0),
                    onPressed: () {
                      MemoriaApp.carrito[p.id] = cantidadLlevada + nuevaCantidad;
                      Navigator.pop(context); 
                      _mostrarMensaje('Añadido a tu canasta: ${p.nombre}', icono: Icons.check_circle);
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_shopping_cart_rounded, size: 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Text('AÑADIR A LA CANASTA', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5)),
                                Text('Suma Bs. ${totalAnadir.toStringAsFixed(2)} (Ref. \$${refDolar.toStringAsFixed(2)})', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                              ],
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
      ),
    );
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _mostrarDialogoAporteComunitario(String codigo) async {
    TextEditingController reporteCtrl = TextEditingController();
    await showModalBottomSheet( 
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(top: 25, left: 24, right: 24, bottom: MediaQuery.of(context).viewInsets.bottom + 25),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(35))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: _colorSecundario.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(Icons.volunteer_activism_rounded, size: 40, color: _colorSecundario),
            ),
            const SizedBox(height: 15),
            const Text('¡Aporte Comunitario!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Text('Definitivamente este producto es nuevo y no está en nuestra base de datos cooperativa.\n¿Cómo se llama?', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.grey[700], height: 1.4)),
            const SizedBox(height: 25),
            TextField(
              controller: reporteCtrl, 
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Ej: Galletas María 100g', 
                filled: true, fillColor: Colors.grey[100],
                prefixIcon: const Icon(Icons.edit_outlined, color: Colors.grey),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: _colorPrimario, width: 2)),
              )
            ),
            const SizedBox(height: 25),
            Row(
              children: [
                Expanded(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('En otro momento', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _colorPrimario, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), elevation: 0, padding: const EdgeInsets.symmetric(vertical: 16)),
                    onPressed: () async {
                      if (reporteCtrl.text.trim().isNotEmpty) {
                        await FirebaseFirestore.instance.collection('reportes_codigos').add({
                          'codigo': codigo, 
                          'nombre_sugerido': reporteCtrl.text.trim(), 
                          'tipo': 'NUEVO_PRODUCTO',
                          'fecha': FieldValue.serverTimestamp(),
                          'revisado': false
                        });
                        
                        if (!context.mounted) return; // <-- Escudo de seguridad añadido
                        
                        Navigator.pop(context);
                        _mostrarMensaje('¡Gracias por tu aporte a la cooperativa!', icono: Icons.favorite_rounded);
                      }
                    },
                    child: const Text('Enviar Sugerencia', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (mounted) setState(() => _isProcessing = false);
  }

  void _mostrarMensaje(String msj, {bool esError = false, IconData? icono}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icono ?? (esError ? Icons.error_outline : Icons.info_outline), color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(msj, style: const TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
        backgroundColor: esError ? Colors.redAccent : _colorPrimario,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        margin: const EdgeInsets.all(15),
      )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, 
      body: Stack(
        children: [
          MobileScanner(
            controller: _cameraController,
            onDetect: (capture) {
              if (_isProcessing) return; 
              final String code = capture.barcodes.first.rawValue ?? "";
              if (code.isNotEmpty) {
                setState(() => _isProcessing = true);
                _buscarProductoEnFirebase(code);
              }
            },
          ),
          const Positioned.fill(child: SoftOverlayWithHole()),
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Verificador de Precios', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 0.5)),
                const SizedBox(height: 10),
                const Text('Apunta el código en el recuadro', style: TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 30),
                SizedBox(
                  width: 260, height: 260,
                  child: Stack(
                    children: [
                      Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), border: Border.all(color: Colors.white.withValues(alpha: 0.4), width: 3))),
                      ScannerBarAnimation(color: _colorPrimario),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _burbujaBoton(Icons.close_rounded, () => Navigator.pop(context)),
                  Row(
                    children: [
                      _burbujaBoton(_isTorchOn ? Icons.lightbulb : Icons.lightbulb_outline, () async {
                        await _cameraController.toggleTorch();
                        setState(() => _isTorchOn = !_isTorchOn);
                      }),
                      const SizedBox(width: 15),
                      _burbujaBoton(Icons.photo_library_outlined, _leerQRDesdeGaleria),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 30, left: 0, right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.storefront_rounded, color: Colors.white.withValues(alpha: 0.5), size: 16),
                const SizedBox(width: 5),
                Text('Productores Bojo', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontWeight: FontWeight.bold, fontSize: 12)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _burbujaBoton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }
}

class SoftOverlayWithHole extends StatelessWidget {
  const SoftOverlayWithHole({super.key});
  @override Widget build(BuildContext context) { return CustomPaint(painter: HolePainter()); }
}

class HolePainter extends CustomPainter {
  @override void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.6); 
    final rectTotal = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final rectHole = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: 260, height: 260), const Radius.circular(30)));
    canvas.drawPath(Path.combine(PathOperation.difference, rectTotal, rectHole), paint);
  }
  @override bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class ScannerBarAnimation extends StatefulWidget {
  final Color color;
  const ScannerBarAnimation({super.key, required this.color});
  @override State<ScannerBarAnimation> createState() => _ScannerBarAnimationState();
}

class _ScannerBarAnimationState extends State<ScannerBarAnimation> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl; late Animation<double> _anim;
  @override void initState() { super.initState(); _ctrl = AnimationController(duration: const Duration(seconds: 2), vsync: this)..repeat(reverse: true); _anim = Tween<double>(begin: 10, end: 250).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutSine)); }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) { 
    return AnimatedBuilder(animation: _anim, builder: (context, child) {
      return Positioned(
        top: _anim.value, left: 10, right: 10,
        child: Container(
          height: 4, 
          decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(5), boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.6), blurRadius: 15, spreadRadius: 3)]),
        ),
      );
    }); 
  }
}