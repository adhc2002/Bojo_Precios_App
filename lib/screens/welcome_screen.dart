// lib/screens/welcome_screen.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart'; 
import 'package:cached_network_image/cached_network_image.dart'; // <-- AGREGADO
import 'shop/catalogo_screen.dart';
import 'scanner_screen.dart'; 

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late AnimationController _bgController; 
  int _tutorialStep = 0; 
  final PageController _pageController = PageController(); 
  late Stream<DocumentSnapshot> _configStream;

  final List<Map<String, dynamic>> _tutorialSteps = [
    {
      'icono': Icons.qr_code_scanner_rounded,
      'titulo': '1. ESCANEA Y BUSCA',
      'desc': 'Usa el escáner o busca por nombre para armar tu lista a la tasa del día.',
    },
    {
      'icono': Icons.scale_outlined,
      'titulo': '2. AJUSTA CANTIDADES',
      'desc': 'Toca el producto y define Kilos, Unidades o Bultos (¡Tú mandas!).',
    },
    {
      'icono': Icons.receipt_long_outlined,
      'titulo': '3. PAGA RÁPIDO',
      'desc': 'Muestra el QR en caja. Evita colas y sorpresas con el monto total.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(vsync: this, duration: const Duration(seconds: 25))..repeat(reverse: true);
    _configStream = FirebaseFirestore.instance.collection('configuracion_app').doc('principal').snapshots();
    _iniciarRotadorTutorial();
  }

  @override
  void dispose() {
    _bgController.dispose();
    _pageController.dispose(); 
    super.dispose();
  }

  void _iniciarRotadorTutorial() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 6));
      if (mounted && _pageController.hasClients) {
        int nextStep = (_tutorialStep + 1) % _tutorialSteps.length;
        _pageController.animateToPage(
          nextStep,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutQuart,
        );
      }
    }
  }

  Future<void> _abrirEnlace(String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el enlace. Verifica tu conexión.'))
        );
      }
    }
  }

  void _mostrarImagenCompleta(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                // --- CAMBIADO A CACHÉ ---
                child: CachedNetworkImage(
                  imageUrl: imageUrl, 
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.white)),
                  errorWidget: (context, url, error) => const Icon(Icons.broken_image, color: Colors.white, size: 50),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.cancel, color: Colors.white, size: 35),
              onPressed: () => Navigator.pop(context),
            )
          ],
        ),
      ),
    );
  }

  void _manejarBotonWhatsapp(BuildContext context, List<dynamic> numeros, Color color) {
    if (numeros.isEmpty) {
      _abrirEnlace('https://wa.me/584120000000'); 
      return;
    }
    if (numeros.length == 1) {
      _abrirEnlace('https://wa.me/${numeros[0]['numero']}');
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.support_agent, color: color),
            const SizedBox(width: 10),
            const Text('Soporte Bojo', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Con qué departamento deseas comunicarte?', style: TextStyle(color: Colors.grey, fontSize: 13)),
            const SizedBox(height: 15),
            ...numeros.map((numData) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
                child: Icon(Icons.chat_bubble_outline, color: color, size: 20),
              ),
              title: Text(numData['nombre'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text('+${numData['numero']}', style: const TextStyle(fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                _abrirEnlace('https://wa.me/${numData['numero']}');
              },
            )),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar', style: TextStyle(color: Colors.grey)))],
      )
    );
  }

  void _mostrarAcercaDe(BuildContext context, String texto, Color color) {
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          backgroundColor: Colors.white.withValues(alpha: 0.95),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25), side: BorderSide(color: color.withValues(alpha: 0.2))),
          title: Text('Nuestra Historia', style: TextStyle(color: color, fontWeight: FontWeight.bold, letterSpacing: 1)),
          content: SingleChildScrollView(child: Text(texto, style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.black87))),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text('Cerrar', style: TextStyle(color: color, fontWeight: FontWeight.bold)))],
        ),
      ),
    );
  }

  String _obtenerFondoPorHora(Map<String, dynamic>? fondosFirebase) {
    final hora = DateTime.now().hour;
    String urlManana = 'https://images.unsplash.com/photo-1500382017468-9049fed747ef?q=80&w=800'; 
    String urlTarde = 'https://images.unsplash.com/photo-1595434091143-b375ace5d468?q=80&w=800';
    String urlNoche = 'https://images.unsplash.com/photo-1472214103451-9374bd1c798e?q=80&w=800';

    if (fondosFirebase != null) {
      if (fondosFirebase['manana'] != null) urlManana = fondosFirebase['manana'];
      if (fondosFirebase['tarde'] != null) urlTarde = fondosFirebase['tarde'];
      if (fondosFirebase['noche'] != null) urlNoche = fondosFirebase['noche'];
    }

    if (hora >= 5 && hora < 12) {
  return urlManana;
} else if (hora >= 12 && hora < 18) {
  return urlTarde;
} else {
  return urlNoche; 
} 
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, 
      body: StreamBuilder<DocumentSnapshot>(
        stream: _configStream, 
        builder: (context, snapshot) {
          
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

          Map<String, dynamic>? fondosDinamicos;
          List<dynamic> numerosWhatsapp = [];
          String mensajeDia = '';
          bool mostrarMensaje = false;
          String acercaDe = 'Cooperativa Productores Bojo - Sanare.';
          List<dynamic> fotosCartelera = []; 

          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>;
            mensajeDia = data['mensaje_del_dia'] ?? '';
            mostrarMensaje = data['mostrar_mensaje'] ?? false;
            acercaDe = data['acerca_de_nosotros'] ?? acercaDe;
            fotosCartelera = data['fotos_informativas'] ?? []; 
            fondosDinamicos = data['fondos_dinamicos']; 
            numerosWhatsapp = data['numeros_whatsapp'] ?? []; 
          }

          String fondoUrl = _obtenerFondoPorHora(fondosDinamicos); 
          final colorPrimario = Theme.of(context).primaryColor;
          final colorSecundario = Theme.of(context).colorScheme.secondary;

          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _bgController,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: 1.0 + (_bgController.value * 0.1), 
                      // --- CAMBIADO A CACHÉ ---
                      child: CachedNetworkImage(
                        imageUrl: fondoUrl, 
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(color: Colors.black87),
                        errorWidget: (context, url, error) => Container(color: Colors.black),
                      )
                    );
                  },
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.2), Colors.black.withValues(alpha: 0.6), Colors.black.withValues(alpha: 0.95)])),
                ),
              ),

              SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height - MediaQuery.of(context).padding.top - MediaQuery.of(context).padding.bottom),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 20, left: 25, right: 25),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('APP OFICIAL', style: TextStyle(color: Colors.white70, fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.bold)),
                                    Text('SANARE', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1, height: 1.2)),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), shape: BoxShape.circle, border: Border.all(color: Colors.white12)),
                                  child: Icon(Icons.store_mall_directory_rounded, size: 26, color: colorSecundario),
                                ),
                              ],
                            ),
                          ).animate().fadeIn(duration: 800.ms).slideY(begin: -0.2),

                          const SizedBox(height: 30),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown, 
                                child: Text(
                                  'PRODUCTORES BOJO', 
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.oswald(
                                    fontSize: 55, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2, height: 0.9,
                                    shadows: [Shadow(color: Colors.black.withValues(alpha: 0.5), offset: const Offset(3, 3), blurRadius: 5), Shadow(color: colorSecundario.withValues(alpha: 0.4), offset: const Offset(-2, -2), blurRadius: 3)],
                                  ),
                                ),
                              ),
                            ).animate(delay: 200.ms).fadeIn(duration: 800.ms).scale(begin: const Offset(1.05, 1.05)),
                          ),

                          const SizedBox(height: 30),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(25),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), border: Border.all(color: Colors.white.withValues(alpha: 0.15)), borderRadius: BorderRadius.circular(25)),
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        height: 85, 
                                        child: PageView.builder(
                                          controller: _pageController,
                                          onPageChanged: (index) => setState(() => _tutorialStep = index),
                                          itemCount: _tutorialSteps.length,
                                          itemBuilder: (context, index) {
                                            return Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Icon(_tutorialSteps[index]['icono'], color: colorSecundario, size: 20),
                                                    const SizedBox(width: 8),
                                                    Text(_tutorialSteps[index]['titulo'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 1)),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Text(_tutorialSteps[index]['desc'], textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12, height: 1.3)),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: List.generate(_tutorialSteps.length, (index) => AnimatedContainer(duration: 300.ms, margin: const EdgeInsets.symmetric(horizontal: 4), width: _tutorialStep == index ? 20 : 6, height: 6, decoration: BoxDecoration(color: _tutorialStep == index ? colorSecundario : Colors.white30, borderRadius: BorderRadius.circular(3)))),
                                      ),
                                      if (mostrarMensaje && mensajeDia.isNotEmpty) ...[
                                        const Divider(color: Colors.white12, height: 20),
                                        Row(
                                          children: [
                                            Icon(Icons.campaign_rounded, color: colorSecundario.withValues(alpha: 0.8), size: 16),
                                            const SizedBox(width: 8),
                                            Expanded(child: Text('HOY: $mensajeDia', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12, fontWeight: FontWeight.bold))),
                                          ],
                                        ),
                                      ]
                                    ],
                                  ),
                                ),
                              ),
                            ).animate(delay: 400.ms).fadeIn(duration: 600.ms).slideY(begin: 0.1),
                          ),

                          const Spacer(),

                          if (fotosCartelera.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 25),
                              child: Row(
                                children: [
                                  Icon(Icons.push_pin_rounded, color: colorSecundario, size: 16),
                                  const SizedBox(width: 8),
                                  const Text('CARTELERA Y ANUNCIOS', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                                ],
                              ),
                            ).animate(delay: 600.ms).fadeIn(duration: 600.ms),
                            const SizedBox(height: 12),
                            
                            SizedBox(
                              height: 160, 
                              child: ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                scrollDirection: Axis.horizontal,
                                physics: const BouncingScrollPhysics(),
                                itemCount: fotosCartelera.length,
                                itemBuilder: (context, index) {
                                  var item = fotosCartelera[index] as Map<String, dynamic>;
                                  String tipo = item['tipo'] ?? 'imagen';
                                  String urlDestino = item['urlDestino'] ?? '';
                                  String imageUrl = item['imageUrl'] ?? '';
                                  Color colorFondo = Color(int.parse(item['colorFondo'] ?? '0xFF2E7D32'));

                                  return GestureDetector(
                                    onTap: () {
                                      if (urlDestino.isNotEmpty) {
                                        _abrirEnlace(urlDestino);
                                      } else if (tipo == 'imagen' && imageUrl.isNotEmpty) {
                                        _mostrarImagenCompleta(context, imageUrl);
                                      }
                                    },
                                    child: Container(
                                      width: 280, 
                                      margin: const EdgeInsets.only(right: 18, bottom: 8),
                                      decoration: BoxDecoration(
                                        color: tipo == 'texto' ? colorFondo : Colors.white.withValues(alpha: 0.05),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: Colors.white12),
                                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4))]
                                      ),
                                      clipBehavior: Clip.hardEdge,
                                      child: Stack(
                                        children: [
                                          if (tipo == 'imagen' && imageUrl.isNotEmpty)
                                            Positioned.fill(
                                              // --- CAMBIADO A CACHÉ ---
                                              child: CachedNetworkImage(
                                                imageUrl: imageUrl, 
                                                fit: BoxFit.cover, 
                                                color: urlDestino.isNotEmpty ? Colors.black.withValues(alpha: 0.2) : null,
                                                colorBlendMode: urlDestino.isNotEmpty ? BlendMode.darken : null,
                                                placeholder: (context, url) => Container(color: Colors.white10),
                                                errorWidget: (context, url, error) => Container(color: Colors.white10, child: const Icon(Icons.broken_image, color: Colors.grey)),
                                              ),
                                            ),
                                          
                                          if (tipo == 'texto' || (tipo == 'imagen' && item['titulo'].toString().isNotEmpty))
                                            Positioned(
                                              bottom: 0, left: 0, right: 0,
                                              top: tipo == 'texto' ? 0 : null,
                                              child: Container(
                                                padding: const EdgeInsets.all(15),
                                                decoration: tipo == 'texto' ? null : BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: 0.9)])),
                                                child: Column(
                                                  mainAxisAlignment: tipo == 'texto' ? MainAxisAlignment.center : MainAxisAlignment.end,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(item['titulo'].toString().toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1), maxLines: 2, overflow: TextOverflow.ellipsis),
                                                    if (tipo == 'texto' && item['descripcion'] != null)
                                                      Padding(padding: const EdgeInsets.only(top: 5), child: Text(item['descripcion'], style: const TextStyle(color: Colors.white70, fontSize: 12), maxLines: 3, overflow: TextOverflow.ellipsis)),
                                                  ],
                                                ),
                                              ),
                                            ),

                                          // Indicadores de Interacción
                                          if (urlDestino.isNotEmpty)
                                            Positioned(
                                              top: 10, right: 10,
                                              child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(10)), child: Row(mainAxisSize: MainAxisSize.min, children: [Text('TOCA', style: TextStyle(color: colorPrimario, fontWeight: FontWeight.bold, fontSize: 10)), const SizedBox(width: 4), Icon(Icons.open_in_new, size: 12, color: colorPrimario)])),
                                            ),
                                          if (urlDestino.isEmpty && tipo == 'imagen')
                                            const Positioned(top: 10, right: 10, child: CircleAvatar(backgroundColor: Colors.black45, radius: 14, child: Icon(Icons.zoom_out_map, color: Colors.white, size: 14))),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ).animate(delay: 800.ms).fadeIn(duration: 600.ms),
                          ],
                          const SizedBox(height: 30),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Container(
                                    height: 65,
                                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 5))]),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: () async {
                                          await Navigator.push(context, MaterialPageRoute(builder: (context) => const ScannerScreen()));
                                          if (mounted) setState(() {}); 
                                        },
                                        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.qr_code_scanner_rounded, size: 24, color: Colors.black87), SizedBox(height: 4), Text('ESCANEAR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1, color: Colors.black87))]),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  flex: 3,
                                  child: Container(
                                    height: 65,
                                    decoration: BoxDecoration(color: colorPrimario, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: colorPrimario.withValues(alpha: 0.4), blurRadius: 12, offset: const Offset(0, 5))]),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: () { Navigator.push(context, MaterialPageRoute(builder: (context) => const CatalogoScreen())); },
                                        child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('VER CATÁLOGO', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white)), SizedBox(width: 8), Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.white)]),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ).animate(delay: 1000.ms).fadeIn(duration: 800.ms).slideY(begin: 0.2),

                          const SizedBox(height: 20),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: [
                                Expanded(child: _botonMiniSecundario(icon: Icons.info_outline, label: 'NOSOTROS', colorSecundario: colorSecundario, onTap: () => _mostrarAcercaDe(context, acercaDe, colorPrimario))),
                                const SizedBox(width: 10),
                                Expanded(child: _botonMiniSecundario(icon: Icons.chat_bubble_outline_rounded, label: 'SOPORTE WA', colorSecundario: colorSecundario, onTap: () => _manejarBotonWhatsapp(context, numerosWhatsapp, colorPrimario))),
                              ],
                            ),
                          ).animate(delay: 1200.ms).fadeIn(duration: 800.ms),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _botonMiniSecundario({required IconData icon, required String label, required Color colorSecundario, required VoidCallback onTap}) {
    return Container(
      height: 50,
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white.withValues(alpha: 0.1))),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: colorSecundario, size: 16), const SizedBox(width: 4), Flexible(child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5), overflow: TextOverflow.ellipsis))]),
          ),
        ),
      ),
    );
  }
}