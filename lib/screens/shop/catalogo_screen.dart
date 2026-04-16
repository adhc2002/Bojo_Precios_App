// lib/screens/shop/catalogo_screen.dart

import 'dart:async';
import 'dart:convert'; 
import 'package:http/http.dart' as http; 
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart'; // <-- AGREGADO
import '../../models/producto.dart'; 
import '../scanner_screen.dart';
import 'package:flutter/cupertino.dart';
import 'carrito_screen.dart';

class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _espacioActivo = 'TODOS'; 
  Timer? _debounce;

  List<Producto> _productosCacheados = [];
  bool _estaCargandoInicialmente = true;
  StreamSubscription? _suscripcionFirebase;
  StreamSubscription? _suscripcionConfig;
  StreamSubscription? _suscripcionSistema;
  
  bool _estaOnline = false; 
  String _fechaExcel = 'Consultando...'; 
  double _tasaDolar = 0.0; 
  String _marcaAguaUrl = 'https://images.unsplash.com/photo-1698230653391-85ffb85f94c3?q=80&w=387&auto=format&fit=crop'; 

  Color _colorPrimario = const Color(0xFF2E7D32); 
  Color _colorSecundario = const Color(0xFFEF6C00); 


  @override
  void initState() {
    super.initState();
    _cargarDatosLocales();
    _obtenerTasaDolarAPI(); 
    _iniciarEscuchaSilenciosa();
  }

  @override
  void dispose() {
    _suscripcionFirebase?.cancel();
    _suscripcionConfig?.cancel();
    _suscripcionSistema?.cancel();
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _obtenerTasaDolarAPI() async {
    try {
      final response = await http.get(Uri.parse('https://ve.dolarapi.com/v1/dolares/oficial'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            _tasaDolar = (data['promedio'] ?? 0).toDouble();
          });
        }
      }
    } catch (e) {
      debugPrint("Error al obtener la tasa: $e");
    }
  }

  Future<void> _cargarDatosLocales() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _fechaExcel = prefs.getString('fecha_actualizacion') ?? 'Esperando conexión...';
    });
  }

  void _iniciarEscuchaSilenciosa() {
    _suscripcionConfig = FirebaseFirestore.instance
        .collection('configuracion_app')
        .doc('principal')
        .snapshots()
        .listen((doc) {
      if (doc.exists && doc.data() != null) {
        var data = doc.data()!;
        if (mounted) {
          setState(() {
            if (data.containsKey('tema')) {
              var temaData = data['tema'];
              _colorPrimario = Color(temaData['color_primario'] ?? 0xFF2E7D32);
              _colorSecundario = Color(temaData['color_secundario'] ?? 0xFFEF6C00);
              if (temaData['marca_agua_url'] != null && temaData['marca_agua_url'].toString().isNotEmpty) {
                _marcaAguaUrl = temaData['marca_agua_url'];
              }
            }
          });
        }
      } 
    });

    _suscripcionSistema = FirebaseFirestore.instance
        .collection('configuracion')
        .doc('sistema')
        .snapshots()
        .listen((doc) {
      if (doc.exists && doc.data() != null) {
        var data = doc.data()!;
        if (data.containsKey('tasa_dolar')) {
          setState(() {
            _tasaDolar = (data['tasa_dolar'] ?? 0).toDouble();
          });
        }
        if (data.containsKey('ultima_actualizacion_excel')) {
          _procesarYGuardarFecha(data['ultima_actualizacion_excel']);
        }
      }
    });

    _suscripcionFirebase = FirebaseFirestore.instance
        .collection('productos')
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      final nuevosProductos = snapshot.docs.map((doc) {
        final data = doc.data();
        return Producto(
          id: doc.id,
          nombre: data['nombre'] ?? '',
          precio: (data['precio'] ?? 0).toDouble(),
          unidad: data['unidad'] ?? '',
          imageUrl: data['imageUrl'] ?? '',
          categoria: data['categoria'] ?? 'OTROS',
          enExistencia: data['enExistencia'] ?? false,
          seVendePorPeso: data['seVendePorPeso'] ?? false,
          unidadesAlternas: data['unidades_alternas'] != null 
        ? List<Map<String, dynamic>>.from(data['unidades_alternas']) 
        : [],
        );
      }).toList();

      if (mounted) {
        setState(() {
          _productosCacheados = nuevosProductos;
          _estaCargandoInicialmente = false;
          _estaOnline = !snapshot.metadata.isFromCache; 
        });
      }
    });
  }

  void _procesarYGuardarFecha(dynamic data) async {
    String fechaFinal = '';
    if (data is Timestamp) {
      DateTime excelDate = data.toDate();
      String horaStr = "${excelDate.hour > 12 ? excelDate.hour - 12 : (excelDate.hour == 0 ? 12 : excelDate.hour)}:${excelDate.minute.toString().padLeft(2, '0')} ${excelDate.hour >= 12 ? 'PM' : 'AM'}";
      fechaFinal = "${excelDate.day.toString().padLeft(2, '0')}/${excelDate.month.toString().padLeft(2, '0')}/${excelDate.year} a las $horaStr";
    } else if (data is String) {
      fechaFinal = data;
    }

    if (fechaFinal.isNotEmpty && mounted) {
      setState(() {
        _fechaExcel = fechaFinal;
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('fecha_actualizacion', fechaFinal);
    }
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        _searchQuery = query.toLowerCase();
        if (_searchQuery.isNotEmpty) {
          _espacioActivo = 'TODOS'; 
        }
      });
    });
  }

  void _limpiarBuscador() {
    _searchCtrl.clear();
    setState(() => _searchQuery = '');
  }

  void _sumarCantidad(Producto p) {
    double cantidadActual = MemoriaApp.carrito[p.id] ?? 0.0;
    double paso = p.seVendePorPeso ? 0.5 : 1.0; 
    setState(() {
      MemoriaApp.carrito[p.id] = cantidadActual + paso;
    });
  }

  void _restarCantidad(Producto p) {
    double cantidadActual = MemoriaApp.carrito[p.id] ?? 0.0;
    double paso = p.seVendePorPeso ? 0.5 : 1.0;
    
    if (cantidadActual - paso <= 0) {
      setState(() => MemoriaApp.carrito.remove(p.id));
    } else {
      setState(() => MemoriaApp.carrito[p.id] = cantidadActual - paso);
    }
  }

  void _mostrarPanelCantidadExacta(Producto p) {
    double cantidadTemp = MemoriaApp.carrito[p.id] ?? (p.seVendePorPeso ? 1.0 : 1.0);
    TextEditingController cantidadCtrl = TextEditingController(text: p.seVendePorPeso ? cantidadTemp.toStringAsFixed(2) : cantidadTemp.toInt().toString());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          double totalParcial = p.precio * cantidadTemp;

          void actualizarInput(double nuevaCant) {
            if (nuevaCant < 0) nuevaCant = 0;
            setModalState(() {
              cantidadTemp = nuevaCant;
              cantidadCtrl.text = p.seVendePorPeso ? cantidadTemp.toStringAsFixed(2) : cantidadTemp.toInt().toString();
            });
          }

          return Container(
            padding: EdgeInsets.only(top: 15, left: 20, right: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
              boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, spreadRadius: 5)]
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 60, height: 60,
                      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
                      clipBehavior: Clip.hardEdge,
                      // --- CAMBIADO A CACHÉ ---
                      child: p.imageUrl.isNotEmpty ? CachedNetworkImage(
                        imageUrl: p.imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (c, u) => const Padding(padding: EdgeInsets.all(15), child: CircularProgressIndicator(strokeWidth: 3)),
                        errorWidget: (c, u, e) => Icon(Icons.inventory_2, color: Colors.grey[400])
                      ) : Icon(Icons.inventory_2, color: Colors.grey[400]),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.nombre, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, height: 1.1), maxLines: 2),
                          const SizedBox(height: 4),
                          Text('Bs. ${p.precio.toStringAsFixed(2)} x ${p.unidad}', style: TextStyle(color: _colorPrimario, fontWeight: FontWeight.w900, fontSize: 15)),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 30),
                Wrap(
                  spacing: 10, runSpacing: 10, alignment: WrapAlignment.center,
                  children: [
                    if (p.seVendePorPeso) ...[
                      _BotonRapido(texto: '+ 0.5 ${p.unidad}', onTap: () => actualizarInput(cantidadTemp + 0.5), color: _colorPrimario),
                      _BotonRapido(texto: '+ 1 ${p.unidad}', onTap: () => actualizarInput(cantidadTemp + 1.0), color: _colorPrimario),
                    ] else ...[
                      _BotonRapido(texto: '+ 1 ${p.unidad}', onTap: () => actualizarInput(cantidadTemp + 1.0), color: _colorPrimario),
                      ...p.unidadesAlternas.map((ua) => _BotonRapido(
                        texto: '+ 1 ${ua['nombre']} (${ua['factor']})', 
                        onTap: () => actualizarInput(cantidadTemp + (ua['factor'] as num).toDouble()), 
                        color: _colorPrimario
                      )),
                    ]
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cantidadCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(labelText: p.seVendePorPeso ? 'Cantidad exacta (Ej: 1.5)' : 'Cantidad exacta', border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)), suffixText: p.unidad),
                        onChanged: (val) {
                          double? parseado = double.tryParse(val);
                          if (parseado != null) setModalState(() => cantidadTemp = parseado);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (MemoriaApp.carrito.containsKey(p.id))
                      Expanded(
                        flex: 1,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: Colors.red, padding: const EdgeInsets.symmetric(vertical: 18), side: const BorderSide(color: Colors.redAccent), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                          onPressed: () {
                            setState(() => MemoriaApp.carrito.remove(p.id));
                            Navigator.pop(context);
                          },
                          child: const Icon(Icons.delete_outline),
                        ),
                      ),
                    if (MemoriaApp.carrito.containsKey(p.id)) const SizedBox(width: 15),
                    Expanded(
                      flex: 3,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _colorPrimario, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 18),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), elevation: 0,
                        ),
                        onPressed: () {
                          if (cantidadTemp > 0) {
                            setState(() => MemoriaApp.carrito[p.id] = cantidadTemp);
                          } else {
                            setState(() => MemoriaApp.carrito.remove(p.id));
                          }
                          Navigator.pop(context);
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_outline), const SizedBox(width: 8),
                            Text('CONFIRMAR (Bs. ${totalParcial.toStringAsFixed(2)})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              ],
            ),
          );
        }
      )
    );
  }

  IconData _getIconoPasillo(String categoria) {
    final cat = categoria.toLowerCase();
    if (cat.contains('vivere') || cat.contains('vívere')) return Icons.shopping_bag_outlined;
    if (cat.contains('verdura') || cat.contains('fruta') || cat.contains('aliño')) return Icons.eco_outlined;
    if (cat.contains('carne') || cat.contains('pollo') || cat.contains('pescado')) return Icons.set_meal_outlined;
    if (cat.contains('charcut')) return Icons.kitchen_outlined;
    if (cat.contains('limpieza') || cat.contains('aseo')) return Icons.cleaning_services_outlined;
    if (cat.contains('helado') || cat.contains('chucheria')) return Icons.icecream_outlined;
    return Icons.grid_view_rounded;
  }

  @override
  Widget build(BuildContext context) {
    if (_estaCargandoInicialmente && _productosCacheados.isEmpty) {
      return Scaffold(body: Center(child: CircularProgressIndicator(color: _colorPrimario)));
    }

    final productosVisibles = _productosCacheados.where((p) {
      final coincideTexto = _searchQuery.isEmpty || p.nombre.toLowerCase().contains(_searchQuery);
      final coincideFiltro = _espacioActivo == 'TODOS' || p.categoria.trim().toUpperCase() == _espacioActivo;
      return p.enExistencia && coincideTexto && coincideFiltro;
    }).toList();

    Set<String> categoriasSet = {'TODOS'}; 
    for (var p in _productosCacheados) {
      if (p.enExistencia && p.categoria.trim().isNotEmpty) {
        categoriasSet.add(p.categoria.trim().toUpperCase());
      }
    }
    
    List<String> listaEspacios = categoriasSet.toList()..sort();
    listaEspacios.remove('TODOS');
    listaEspacios.insert(0, 'TODOS'); 

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), 
      
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.05, 
              // --- CAMBIADO A CACHÉ ---
              child: CachedNetworkImage(
                imageUrl: _marcaAguaUrl,
                fit: BoxFit.cover,
                repeat: ImageRepeat.repeat,
                placeholder: (c, u) => const SizedBox(),
                errorWidget: (c, u, e) => const SizedBox(),
              ),
            ),
          ),

          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                expandedHeight: 130,
                floating: true,
                pinned: true,
                elevation: 0,
                backgroundColor: _colorPrimario,
                iconTheme: const IconThemeData(color: Colors.white),
                title: const Text('Catálogo Bojo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                centerTitle: true,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft, end: Alignment.bottomRight,
                        colors: [_colorPrimario, _colorPrimario.withValues(alpha: 0.8)]
                      )
                    ),
                  ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(70), 
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 5, offset: const Offset(0, 2))]),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: _onSearchChanged,
                              decoration: InputDecoration(
                                hintText: '¿Qué buscas hoy?', hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                                prefixIcon: Icon(Icons.search, color: _colorSecundario), 
                                suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: const Icon(Icons.cancel, color: Colors.grey, size: 18), onPressed: _limpiarBuscador) : null,
                                border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          onTap: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (context) => const ScannerScreen()));
                            if (mounted) setState(() {}); 
                          },
                          child: Container(
                            height: 50, width: 50,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 5, offset: const Offset(0, 2))]),
                            child: Icon(CupertinoIcons.barcode_viewfinder, color: _colorSecundario, size: 26),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15, 15, 15, 5),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _estaOnline ? _colorPrimario.withValues(alpha: 0.3) : Colors.red.withValues(alpha: 0.3)),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 5, offset: const Offset(0, 2))],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.currency_exchange, size: 18, color: _colorPrimario),
                                const SizedBox(width: 8),
                                const Text('Tasa BCV / Ref:', style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            Text(
                              _tasaDolar > 0 ? 'Bs. ${_tasaDolar.toStringAsFixed(2)}' : 'Consultando...', 
                              style: TextStyle(color: _colorPrimario, fontSize: 16, fontWeight: FontWeight.w900)
                            ),
                          ],
                        ),
                        const Divider(height: 15),
                        Row(
                          children: [
                            Icon(_estaOnline ? Icons.cloud_done : Icons.cloud_off, size: 14, color: _estaOnline ? Colors.green[600] : Colors.red[600]),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Lista actualizada el: $_fechaExcel', 
                                style: TextStyle(fontSize: 11, color: Colors.grey[700]), 
                                overflow: TextOverflow.ellipsis
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15, 15, 15, 10),
                  child: Text(
                    _espacioActivo == 'TODOS' ? 'Todos los Productos' : 'Espacio: $_espacioActivo',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.black87, letterSpacing: 0.5),
                  ),
                ),
              ),

              if (productosVisibles.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(50),
                    child: Column(
                      children: [
                        Icon(Icons.search_off_rounded, size: 80, color: Colors.grey[300]),
                        const SizedBox(height: 15),
                        Text('No hay productos aquí', style: TextStyle(color: Colors.grey[500], fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              
              if (productosVisibles.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(15, 0, 15, 100), 
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.58, 
                      mainAxisSpacing: 15,
                      crossAxisSpacing: 15,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final p = productosVisibles[i];
                        return _CardProducto(
                          producto: p,
                          cantidad: MemoriaApp.carrito[p.id] ?? 0,
                          colorPrimario: _colorPrimario,
                          colorSecundario: _colorSecundario,
                          onSumar: () => _sumarCantidad(p),
                          onRestar: () => _restarCantidad(p),
                          onTapExacto: () => _mostrarPanelCantidadExacta(p), 
                        );
                      },
                      childCount: productosVisibles.length,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: AnimatedScale(
        scale: MemoriaApp.carrito.isNotEmpty ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.elasticOut,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 70.0), 
          child: FloatingActionButton.extended(
            backgroundColor: _colorSecundario, 
            elevation: 8,
            onPressed: () async {
              await Navigator.push(
                context, 
                MaterialPageRoute(
                  builder: (context) => CarritoScreen(
                    carritoOriginal: MemoriaApp.carrito, 
                    inventarioCompleto: _productosCacheados,
                  )
                )
              );
              if (mounted) setState(() {});
            }, 
            label: Text('VER COMPRA (${MemoriaApp.carrito.length})', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1)),
            icon: const Icon(Icons.shopping_cart, color: Colors.white),
          ),
        ),
      ),

      bottomNavigationBar: Container(
        height: 75,
        decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -5))]),
        child: SafeArea(
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: listaEspacios.length,
            itemBuilder: (context, index) {
              String espacio = listaEspacios[index];
              bool esActivo = _espacioActivo == espacio;
              String nombreMostrar = espacio == 'TODOS' ? 'Inicio' : espacio[0] + espacio.substring(1).toLowerCase();

              return GestureDetector(
                onTap: () {
                  setState(() {
                    _espacioActivo = espacio;
                    _searchCtrl.clear();
                    _searchQuery = '';
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(color: esActivo ? _colorPrimario.withValues(alpha: 0.1) : Colors.transparent, borderRadius: BorderRadius.circular(15)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(espacio == 'TODOS' ? Icons.home_rounded : _getIconoPasillo(espacio), color: esActivo ? _colorPrimario : Colors.grey[400], size: 24),
                      const SizedBox(height: 4),
                      Text(nombreMostrar, style: TextStyle(color: esActivo ? _colorPrimario : Colors.grey[500], fontSize: 10, fontWeight: esActivo ? FontWeight.w900 : FontWeight.w600, letterSpacing: 0.5)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BotonRapido extends StatelessWidget {
  final String texto;
  final VoidCallback onTap;
  final Color color;
  const _BotonRapido({required this.texto, required this.onTap, required this.color});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8), border: Border.all(color: color.withValues(alpha: 0.5))),
        child: Text(texto, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13)),
      ),
    );
  }
}

class _CardProducto extends StatelessWidget {
  final Producto producto;
  final double cantidad;
  final Color colorPrimario;
  final Color colorSecundario;
  final VoidCallback onSumar;
  final VoidCallback onRestar;
  final VoidCallback onTapExacto;

  const _CardProducto({
    required this.producto, 
    required this.cantidad, 
    required this.colorPrimario,
    required this.colorSecundario,
    required this.onSumar,
    required this.onRestar,
    required this.onTapExacto,
  });

  String _getPlaceholder(String name) {
    String lower = name.toLowerCase();
    if (lower.contains('harina')) return 'https://images.unsplash.com/photo-1586201375761-83865001e31c?q=80&w=300'; 
    if (lower.contains('café') || lower.contains('cafe')) return 'https://images.unsplash.com/photo-1595434091143-b375ace5d468?q=80&w=300'; 
    if (lower.contains('verdura') || lower.contains('fruta') || lower.contains('aliño')) return 'https://images.unsplash.com/photo-1542838132-92c53300491e?q=80&w=300'; 
    if (lower.contains('gelatina')) return 'https://images.unsplash.com/photo-1627471025983-4927b5b5c93c?q=80&w=300'; 
    if (lower.contains('queso') || lower.contains('jamon') || lower.contains('jamón')) return 'https://images.unsplash.com/photo-1486297678162-eb2a19b0a32d?q=80&w=300';
    if (lower.contains('carne') || lower.contains('pollo')) return 'https://images.unsplash.com/photo-1607623814075-e51df1bdc82f?q=80&w=300';
    return 'https://images.unsplash.com/photo-1584473457406-6240486418e9?q=80&w=300'; 
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white, 
        borderRadius: BorderRadius.circular(18), 
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 8, 
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
              clipBehavior: Clip.hardEdge,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // --- CAMBIADO A CACHÉ ---
                  CachedNetworkImage(
                    imageUrl: producto.imageUrl.isNotEmpty ? producto.imageUrl : _getPlaceholder(producto.nombre),
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(color: Colors.grey[100], child: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Colors.teal))),
                    errorWidget: (c, e, s) => Container(color: Colors.grey[100], child: const Icon(Icons.inventory_2, size: 40, color: Colors.grey)),
                  ),
                ],
              ),
            ),
          ),
          
          Expanded(
            flex: 12, 
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      producto.nombre,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Colors.black87, height: 1.2),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    producto.unidad,
                    style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.w600),
                    maxLines: 1,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Bs. ${producto.precio.toStringAsFixed(2)}',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: colorPrimario),
                  ),
                  const SizedBox(height: 8),
                  
                  SizedBox(
                    width: double.infinity,
                    height: 38, 
                    child: cantidad == 0
                        ? Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: colorPrimario.withValues(alpha: 0.5)),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: onSumar, 
                                child: Center(
                                  child: Text('AGREGAR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colorPrimario)),
                                ),
                              ),
                            ),
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color: colorPrimario.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: colorPrimario.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
                                    onTap: onRestar,
                                    child: Container(
                                      width: 35, alignment: Alignment.center,
                                      child: Icon(Icons.remove_rounded, size: 20, color: colorPrimario),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: onTapExacto, 
                                    child: Container(
                                      color: Colors.transparent,
                                      alignment: Alignment.center,
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            producto.seVendePorPeso ? cantidad.toStringAsFixed(2) : cantidad.toInt().toString(),
                                            style: TextStyle(fontWeight: FontWeight.w900, color: colorPrimario, fontSize: 13, height: 1),
                                          ),
                                          const Text('editar', style: TextStyle(fontSize: 8, color: Colors.grey, height: 1)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(12)),
                                    onTap: onSumar,
                                    child: Container(
                                      width: 35, alignment: Alignment.center,
                                      child: Icon(Icons.add_rounded, size: 20, color: colorPrimario),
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
          ),
        ],
      ),
    );
  }
}