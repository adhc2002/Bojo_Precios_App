// lib/screens/nosotros_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NosotrosScreen extends StatelessWidget {
  const NosotrosScreen({super.key});

  void _abrirModalSugerencia(BuildContext context) {
    final TextEditingController sugerenciaCtrl = TextEditingController();
    int estrellas = 5;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 24, right: 24, top: 24),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('¿Cómo podemos mejorar?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87)),
                const SizedBox(height: 10),
                const Text('Tu opinión es vital para el crecimiento de la cooperativa.', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    return IconButton(
                      icon: Icon(index < estrellas ? Icons.star : Icons.star_border, color: Colors.amber, size: 35),
                      onPressed: () => setModalState(() => estrellas = index + 1),
                    );
                  }),
                ),
                const SizedBox(height: 15),
                
                TextField(
                  controller: sugerenciaCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(hintText: 'Escribe tu sugerencia, queja o felicitación aquí...', border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.green[700]!, width: 2))),
                ),
                const SizedBox(height: 20),
                
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green[800], foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                  onPressed: () async {
                    if (sugerenciaCtrl.text.trim().isNotEmpty) {
                      await FirebaseFirestore.instance.collection('sugerencias').add({
                        'estrellas': estrellas,
                        'comentario': sugerenciaCtrl.text.trim(),
                        'fecha': FieldValue.serverTimestamp(),
                      });
                      if (context.mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Gracias por tu aporte!'), backgroundColor: Colors.teal));
                      }
                    }
                  },
                  child: const Text('ENVIAR SUGERENCIA', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 30),
              ],
            ),
          );
        }
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Sobre Nosotros', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)), backgroundColor: Colors.green[800], centerTitle: true, elevation: 0),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // IMAGEN SEGURA Y PERMANENTE
            Image.network('https://images.unsplash.com/photo-1595841696677-6489ff3f8cd1?q=80&w=800&auto=format&fit=crop', height: 220, fit: BoxFit.cover),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Productores Bojo', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.black87)),
                  const SizedBox(height: 10),
                  Text('Nacidos en Sanare, somos una cooperativa integrada a la gran red de Cecosesola. Nuestro propósito es construir relaciones de confianza y llevar alimentos frescos y de calidad directamente de las manos de nuestros productores a tu hogar, fomentando el ahorro y la solidaridad en la comunidad.', style: TextStyle(fontSize: 16, color: Colors.grey[800], height: 1.5)),
                  const SizedBox(height: 40),
                  
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.orange[200]!)),
                    child: Column(
                      children: [
                        Icon(Icons.record_voice_over, size: 40, color: Colors.orange[700]),
                        const SizedBox(height: 15),
                        const Text('¿Tienes algo que decirnos?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        const Text('Ayúdanos a evaluar nuestra atención, los precios o sugiérenos productos que te gustaría ver en el catálogo.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange[700], foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                            onPressed: () => _abrirModalSugerencia(context),
                            child: const Text('CALIFICAR SERVICIO', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        )
                      ],
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}