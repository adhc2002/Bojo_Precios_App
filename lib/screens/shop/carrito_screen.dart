import 'dart:async'; 
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui; 
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:path_provider/path_provider.dart'; 
import 'package:share_plus/share_plus.dart'; 
import 'package:cloud_firestore/cloud_firestore.dart'; 
import '../../models/producto.dart';



class CarritoScreen extends StatefulWidget {
  final Map<String, double> carritoOriginal;
  final List<Producto> inventarioCompleto;

  const CarritoScreen({
    super.key, 
    required this.carritoOriginal, 
    required this.inventarioCompleto
  });

  @override
  State<CarritoScreen> createState() => _CarritoScreenState();
}

class _CarritoScreenState extends State<CarritoScreen> {
  double _tasaBCV = 36.50; 
  bool _cargandoTasa = true;

  Color _colorPrimario = const Color(0xFF2E7D32);
  Color _colorSecundario = const Color(0xFFEF6C00);

  @override
  void initState() {
    super.initState();
    _obtenerTasaBCV();
    _escucharConfiguracion();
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

  Future<void> _obtenerTasaBCV() async {
    try {
      final response = await http.get(Uri.parse('https://ve.dolarapi.com/v1/dolares/oficial'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _tasaBCV = data['promedio'].toDouble();
            _cargandoTasa = false;
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => _cargandoTasa = false);
    }
  }

  List<Map<String, dynamic>> get _itemsActivos {
    List<Map<String, dynamic>> lista = [];
    widget.carritoOriginal.forEach((id, cantidad) {
      final p = widget.inventarioCompleto.firstWhere((prod) => prod.id == id, 
          orElse: () => Producto(id: '0', nombre: 'Desconocido', precio: 0, unidad: 'Und', imageUrl: '', categoria: '', enExistencia: false, seVendePorPeso: false));
      if (p.id != '0') lista.add({'producto': p, 'cantidad': cantidad});
    });
    return lista;
  }

  void _modificarCantidad(String idProducto, Producto p, bool sumar) {
    setState(() {
      double current = widget.carritoOriginal[idProducto] ?? 0;
      double step = p.seVendePorPeso ? 0.5 : 1.0;
      if (sumar) {
        widget.carritoOriginal[idProducto] = current + step;
      } else {
        if (current > step) {
          widget.carritoOriginal[idProducto] = current - step;
        } else {
          widget.carritoOriginal.remove(idProducto);
        }
      }
    });
  }

  void _vaciarCarrito() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Vaciar lista?'),
        content: const Text('Se eliminarán todos los productos de esta lista.'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700], foregroundColor: Colors.white),
            onPressed: () {
              setState(() { widget.carritoOriginal.clear(); });
              Navigator.pop(context);
            },
            child: const Text('Vaciar'),
          ),
        ],
      ),
    );
  }

  // --- BUZÓN CONECTADO AL ADMIN ---
  void _mostrarBuzonSugerencias() {
    TextEditingController sugerenciaCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.mark_email_unread_rounded, color: _colorPrimario),
            const SizedBox(width: 10),
            const Text('Buzón Bojo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView( 
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('¿Qué producto falta o cómo podemos mejorar?', style: TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 15),
              TextField(
                controller: sugerenciaCtrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Escribe aquí tu comentario...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: _colorPrimario, width: 2)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _colorPrimario, foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () async {
              if (sugerenciaCtrl.text.isNotEmpty) {
                await FirebaseFirestore.instance.collection('comentarios_clientes').add({
                  'nombre': 'Cliente (App)', 
                  'mensaje': sugerenciaCtrl.text,
                  'fecha': FieldValue.serverTimestamp(),
                });
                if (!context.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text('¡Mensaje enviado a la cooperativa!'), backgroundColor: _colorPrimario));
                
              }
            },
            child: const Text('Enviar', style: TextStyle(fontWeight: FontWeight.bold)),
          )
        ],
      ),
    );
  }

  double get _totalBolivares {
    double total = 0;
    for (var item in _itemsActivos) {
      final Producto p = item['producto'];
      final double cant = item['cantidad'];
      total += (p.precio * cant);
    }
    return total;
  }

  double get _totalDolares => _tasaBCV <= 0 ? 0 : _totalBolivares / _tasaBCV;

  String _getPlaceholder(String nombre) {
    return 'https://images.unsplash.com/photo-1542838132-92c53300491e?q=80&w=300';
  }

  // COMPARTIR POR WHATSAPP

  Future<ui.Image> _cargarImagenAsset(String path) async {
    final ByteData data = await rootBundle.load(path);
    final Completer<ui.Image> completer = Completer();
    ui.decodeImageFromList(Uint8List.view(data.buffer), (ui.Image img) {
      return completer.complete(img);
    });
    return completer.future;
  }

  Future<void> _compartirQRImage(String datosQR) async {
    

    try {
      final qrValidationResult = QrValidator.validate(
        data: datosQR,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H, 
      );

      final qrCode = qrValidationResult.qrCode;
      if (qrCode == null) throw Exception("No se pudo generar el QR");

      final painter = QrPainter.withQr(
        qr: qrCode,
        dataModuleStyle: QrDataModuleStyle(color: _colorPrimario, dataModuleShape: QrDataModuleShape.circle),
        eyeStyle: QrEyeStyle(color: _colorPrimario, eyeShape: QrEyeShape.circle),
        gapless: true,
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      
      canvas.drawRect(const Rect.fromLTWH(0, 0, 2048, 2048), Paint()..color = Colors.white);
      canvas.translate(224.0, 224.0);
      painter.paint(canvas, const Size(1600, 1600)); 
      
      double centro = 1600 / 2;
      double tamanoFondo = 380; 
      Rect rectFondo = Rect.fromCenter(center: Offset(centro, centro), width: tamanoFondo, height: tamanoFondo);
      canvas.drawRRect(RRect.fromRectAndRadius(rectFondo, const Radius.circular(40)), Paint()..color = Colors.white);

      try {
        final ui.Image logoHuacal = await _cargarImagenAsset('assets/images/huacal.png');
        double tamanoLogo = 300; // Tamaño del logo dentro del cuadro blanco
        Rect rectLogo = Rect.fromCenter(center: Offset(centro, centro), width: tamanoLogo, height: tamanoLogo);
        paintImage(canvas: canvas, rect: rectLogo, image: logoHuacal, fit: BoxFit.contain);
      } catch (e) {
        debugPrint("Logo no encontrado.");
      }
      
      final picture = recorder.endRecording();
      final img = await picture.toImage(2048, 2048);
      final picData = await img.toByteData(format: ui.ImageByteFormat.png);

      if (picData == null) throw Exception("Error al procesar");

      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/lista_bojo.png');
      await file.writeAsBytes(picData.buffer.asUint8List());

      // ignore: deprecated_member_use
      await Share.shareXFiles(
        [XFile(file.path)], 
        text: '🛒 ¡Lista de Productores Bojo! Escanéala en caja para facturar rapidito.'
      );

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      
    }
  }

  String _generarDataParaQR() {
    List<Map<String, dynamic>> dataComprimida = [];
    widget.carritoOriginal.forEach((id, cant) => dataComprimida.add({'id': id, 'c': cant}));
    return json.encode(dataComprimida);
  }

  void _mostrarDialogoQR() {
    String datosQR = _generarDataParaQR();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('TU LISTA BOJO', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _colorPrimario, letterSpacing: 1)),
            const SizedBox(height: 5),
            const Text('Muéstralo en caja o envíalo por WhatsApp', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 25),
            
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _colorPrimario.withValues(alpha: 0.1), width: 2)),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  QrImageView(
                    data: datosQR, 
                    version: QrVersions.auto, 
                    size: 220.0, 
                    backgroundColor: Colors.transparent,
                    dataModuleStyle: QrDataModuleStyle(color: _colorPrimario, dataModuleShape: QrDataModuleShape.circle),
                    eyeStyle: QrEyeStyle(color: _colorPrimario, eyeShape: QrEyeShape.circle),
                    errorCorrectionLevel: QrErrorCorrectLevel.H, // Nivel alto para que se lea aunque tenga el logo
                  ),
                  Container(
                    width: 60, 
                    height: 60,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)]),
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Image.asset(
                        'assets/images/huacal.png',
                        fit: BoxFit.contain,
                        color: _colorPrimario,
                        colorBlendMode: BlendMode.srcIn,
                        errorBuilder: (context, error, stackTrace) => Icon(Icons.storefront, color: _colorPrimario, size: 30),
                      ),
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(height: 25),
            
            Row(
              children: [
                Expanded(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)))),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green[600], foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
                    onPressed: () async {
                      Navigator.pop(context); 
                      await _compartirQRImage(datosQR); 
                    },
                    icon: const Icon(Icons.share, size: 18),
                    label: const FittedBox(fit: BoxFit.scaleDown, child: Text('WHATSAPP', style: TextStyle(fontWeight: FontWeight.bold))),
                  ),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  // UI 

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        title: const Text('Mi Compra', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: _colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          if (widget.carritoOriginal.isNotEmpty)
            IconButton(icon: const Icon(Icons.delete_sweep_rounded), onPressed: _vaciarCarrito),
        ],
      ),
      body: widget.carritoOriginal.isEmpty ? _buildCarritoVacio() : _buildFacturaLimpia(),
    );
  }

  Widget _buildCarritoVacio() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.remove_shopping_cart_outlined, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 20),
          const Text('Aún no tienes productos', style: TextStyle(fontSize: 18, color: Colors.grey)),
          const SizedBox(height: 30),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _colorPrimario, foregroundColor: Colors.white, elevation: 0),
            onPressed: () => Navigator.pop(context),
            child: const Text('Ir al Catálogo'),
          )
        ],
      ),
    );
  }

  Widget _buildFacturaLimpia() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 15, offset: const Offset(0, 5))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCabeceraFactura(),
                  _buildLineaPunteada(),
                  _buildListaProductos(),
                  const Divider(thickness: 1, height: 1),
                  _buildAreaTotales(),
                  _buildAvisoIGTF(),
                ],
              ),
            ),
          ),
        ),
        _buildBotonInferior(),
      ],
    );
  }

  Widget _buildCabeceraFactura() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: _colorPrimario.withValues(alpha: 0.05), borderRadius: const BorderRadius.vertical(top: Radius.circular(15))),
      child: Column(
        children: [
          Icon(Icons.receipt_long, size: 40, color: _colorPrimario),
          const SizedBox(height: 10),
          const Text('PRODUCTORES BOJO', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
          const Text('Sanare, Edo. Lara', style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
            decoration: BoxDecoration(color: _colorPrimario, borderRadius: BorderRadius.circular(20)),
            child: const Text('PRE-FACTURA DETALLADA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
          ),
        ],
      ),
    );
  }

  Widget _buildLineaPunteada() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final boxWidth = constraints.constrainWidth();
          const dashWidth = 5.0;
          const dashHeight = 1.5;
          final dashCount = (boxWidth / (2 * dashWidth)).floor();
          return Flex(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            direction: Axis.horizontal,
            children: List.generate(dashCount, (_) {
              return SizedBox(width: dashWidth, height: dashHeight, child: DecoratedBox(decoration: BoxDecoration(color: Colors.grey[400])));
            }),
          );
        },
      ),
    );
  }

  Widget _buildListaProductos() {
    final items = _itemsActivos;
    return Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final Producto p = item['producto'];
          final double cant = item['cantidad'];
          
          final double subtotalBs = p.precio * cant;
          final double subDolar = _tasaBCV <= 0 ? 0 : subtotalBs / _tasaBCV;
          
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 45, height: 45,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey[200]!),
                    image: DecorationImage(image: NetworkImage(p.imageUrl.isNotEmpty ? p.imageUrl : _getPlaceholder(p.nombre)), fit: BoxFit.cover),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87, height: 1.1), maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text('Bs. ${p.precio.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                          Text(' x ${p.unidad}', style: TextStyle(color: Colors.grey[600], fontSize: 11)),
                        ],
                      ),
                      Text('Ref. \$${subDolar.toStringAsFixed(2)}', style: TextStyle(color: _colorSecundario, fontWeight: FontWeight.bold, fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey[300]!)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(onTap: () => _modificarCantidad(p.id, p, false), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.remove, size: 18, color: Colors.redAccent))),
                      Container(
                        constraints: const BoxConstraints(minWidth: 25),
                        alignment: Alignment.center,
                        child: Text(p.seVendePorPeso ? cant.toStringAsFixed(1) : cant.toInt().toString(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _colorPrimario))
                      ),
                      InkWell(onTap: () => _modificarCantidad(p.id, p, true), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.add, size: 18, color: Colors.green))),
                    ],
                  ),
                )
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildAreaTotales() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Subtotal Compra:', style: TextStyle(fontSize: 14, color: Colors.grey)),
              Text('Bs. ${_totalBolivares.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Tasa BCV Aplicada:', style: TextStyle(fontSize: 14, color: Colors.grey)),
              _cargandoTasa
                  ? const SizedBox(height: 15, width: 15, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('Bs. ${_tasaBCV.toStringAsFixed(2)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _colorPrimario)),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(color: _colorPrimario.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(10), border: Border.all(color: _colorPrimario.withValues(alpha: 0.2))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('TOTAL', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Bs. ${_totalBolivares.toStringAsFixed(2)}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _colorPrimario, height: 1)),
                    const SizedBox(height: 4),
                    // TOTAL EN DOLARES RECALCADO
                    if (!_cargandoTasa)
                      Text('Ref. \$${_totalDolares.toStringAsFixed(2)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvisoIGTF() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.amber[50], borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: Colors.amber[800], size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Esta lista agiliza tus compras. Precios finales en caja. Pagos en Divisas (Efectivo) generan 3% de IGTF.',
              style: TextStyle(fontSize: 10, color: Colors.amber[900], height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBotonInferior() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -5))]),
      child: SafeArea(
        child: Row(
          children: [
            Container(
              height: 55, width: 60,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: _colorPrimario.withValues(alpha: 0.3))),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  onTap: _mostrarBuzonSugerencias,
                  child: Icon(Icons.mark_email_unread_outlined, color: _colorPrimario),
                ),
              ),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Container(
                height: 55,
                decoration: BoxDecoration(color: _colorSecundario, borderRadius: BorderRadius.circular(15), boxShadow: [BoxShadow(color: _colorSecundario.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 5))]),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: _mostrarDialogoQR,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.qr_code_2_rounded, color: Colors.white, size: 24),
                            SizedBox(width: 8),
                            Text('VER Y COMPARTIR LISTA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}