import 'package:bojo_mapa/bojo_mapa.dart';
import 'package:flutter/material.dart';
import '../../config/google_places_config.dart';

class SelectorUbicacionCliente extends StatelessWidget {
  final String contextoZona;
  final double? latitud, longitud;
  const SelectorUbicacionCliente({
    super.key,
    required this.contextoZona,
    this.latitud,
    this.longitud,
  });

  @override
  Widget build(BuildContext context) => MapaComunitarioScreen(
    apiKey: googlePlacesApiKey,
    contexto: contextoZona,
    latitud: latitud,
    longitud: longitud,
  );
}
