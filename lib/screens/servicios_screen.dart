// lib/screens/servicios_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart'; // <-- AGREGADO

class ServiciosScreen extends StatelessWidget {
  const ServiciosScreen({super.key});

  Future<void> _abrirEnlace(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo abrir el enlace.')));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Cartelera y Servicios', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.green[800],
        centerTitle: true,
        elevation: 2,
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('configuracion_app').doc('principal').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Colors.green));
          if (!snapshot.hasData || !snapshot.data!.exists) return const Center(child: Text('Servicios en mantenimiento.', style: TextStyle(color: Colors.grey)));

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final List<dynamic> anuncios = data['fotos_informativas'] ?? [];

          if (anuncios.isEmpty) return const Center(child: Text('Pronto añadiremos más información aquí.', style: TextStyle(color: Colors.grey)));

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            physics: const BouncingScrollPhysics(),
            itemCount: anuncios.length,
            itemBuilder: (context, index) {
              final anuncio = anuncios[index] as Map<String, dynamic>;
              
              String tipo = anuncio['tipo'] ?? 'imagen';
              String urlDestino = anuncio['urlDestino'] ?? '';
              String imageUrl = anuncio['imageUrl'] ?? '';
              String titulo = anuncio['titulo'] ?? '';
              String descripcion = anuncio['descripcion'] ?? '';
              Color colorFondo = Color(int.parse(anuncio['colorFondo'] ?? '0xFF2E7D32'));

              return GestureDetector(
                onTap: () {
                  if (urlDestino.isNotEmpty) {
                    _abrirEnlace(context, urlDestino);
                  } else if (tipo == 'imagen' && imageUrl.isNotEmpty) {
                    _mostrarImagenCompleta(context, imageUrl);
                  }
                },
                child: Card(
                  margin: const EdgeInsets.only(bottom: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  clipBehavior: Clip.antiAlias,
                  elevation: 6,
                  color: tipo == 'texto' ? colorFondo : Colors.white,
                  child: Stack(
                    alignment: Alignment.bottomLeft,
                    children: [
                      // FONDO (IMAGEN O COLOR SÓLIDO)
                      if (tipo == 'imagen' && imageUrl.isNotEmpty)
                        // --- CAMBIADO A CACHÉ ---
                        CachedNetworkImage(
                          imageUrl: imageUrl,
                          height: 250,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          color: urlDestino.isNotEmpty ? Colors.black.withValues(alpha: 0.3) : null,
                          colorBlendMode: urlDestino.isNotEmpty ? BlendMode.darken : null,
                          placeholder: (context, url) => Container(height: 250, color: Colors.grey[200], child: const Center(child: CircularProgressIndicator(color: Colors.green))),
                          errorWidget: (c, e, s) => Container(height: 250, color: Colors.grey[300], child: const Icon(Icons.broken_image, color: Colors.grey, size: 50)),
                        )
                      else if (tipo == 'texto')
                        Container(height: 200, width: double.infinity, color: colorFondo),

                      // DEGRADADO SI ES IMAGEN PARA LEER EL TEXTO
                      if (tipo == 'imagen')
                        Container(
                          height: 250,
                          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Colors.black.withValues(alpha: 0.8), Colors.transparent])),
                        ),
                        
                      // TEXTOS
                      Padding(
                        padding: const EdgeInsets.all(25),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: tipo == 'texto' ? MainAxisAlignment.center : MainAxisAlignment.end,
                          children: [
                            if (titulo.isNotEmpty) Text(titulo.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                            if (descripcion.isNotEmpty && tipo == 'texto')
                              Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: Text(descripcion, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.4)),
                              ),
                          ],
                        ),
                      ),

                      // INDICADORES DE INTERACCIÓN (Arriba a la derecha)
                      if (urlDestino.isNotEmpty)
                        Positioned(
                          top: 15, right: 15,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5)]),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('ABRIR ENLACE', style: TextStyle(color: Colors.green[800], fontWeight: FontWeight.bold, fontSize: 12)),
                                const SizedBox(width: 5),
                                Icon(Icons.open_in_new, size: 16, color: Colors.green[800]),
                              ],
                            ),
                          ),
                        ),
                      if (urlDestino.isEmpty && tipo == 'imagen')
                        const Positioned(
                          top: 15, right: 15,
                          child: CircleAvatar(backgroundColor: Colors.black45, radius: 18, child: Icon(Icons.zoom_out_map, color: Colors.white, size: 18)),
                        )
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}