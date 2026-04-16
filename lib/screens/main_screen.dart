// lib/screens/main_screen.dart

import 'package:flutter/material.dart';
import 'shop/catalogo_screen.dart'; // Tu tienda actual
import 'servicios_screen.dart'; // El nuevo módulo
import 'nosotros_screen.dart'; // El nuevo módulo

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _indiceActual = 0;

  // Las tres pantallas que componen la app
  final List<Widget> _pantallas = [
    const CatalogoScreen(),
    const ServiciosScreen(),
    const NosotrosScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantiene el estado de las pantallas (si buscas algo en la tienda, no se borra al ir a Servicios)
      body: IndexedStack(
        index: _indiceActual,
        children: _pantallas,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, -5))],
        ),
        child: BottomNavigationBar(
          currentIndex: _indiceActual,
          onTap: (index) => setState(() => _indiceActual = index),
          backgroundColor: Colors.white,
          selectedItemColor: Colors.green[800],
          unselectedItemColor: Colors.grey[500],
          selectedFontSize: 12,
          unselectedFontSize: 12,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.storefront), activeIcon: Icon(Icons.storefront, size: 28), label: 'Tienda'),
            BottomNavigationBarItem(icon: Icon(Icons.design_services_outlined), activeIcon: Icon(Icons.design_services, size: 28), label: 'Servicios'),
            BottomNavigationBarItem(icon: Icon(Icons.info_outline), activeIcon: Icon(Icons.info, size: 28), label: 'Nosotros'),
          ],
        ),
      ),
    );
  }
}