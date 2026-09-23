// lib/screens/client/terminos_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TerminosScreen extends StatelessWidget {
  const TerminosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const Color ink = Color(0xFF0F172A);
    const Color inkSoft = Color(0xFF64748B);
    const Color green = Color(0xFF2E7D32);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F7F2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Terminos y Condiciones',
          style: GoogleFonts.philosopher(
            color: ink,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.description_rounded,
                    color: Colors.white, size: 28),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                'MIBOJO',
                style: GoogleFonts.philosopher(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: ink,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(
                'Ultima actualizacion: Julio 2025',
                style: GoogleFonts.dmSans(color: inkSoft, fontSize: 11),
              ),
            ),
            const SizedBox(height: 28),

            _seccion('1. ACEPTACION DE LOS TERMINOS',
                'Al descargar, instalar o usar la aplicacion MIBOJO ("la Aplicacion"), operada por la Cooperativa de Productores Bojo ("la Cooperativa", "nosotros", "nuestro"), usted ("el Usuario") acepta integramente estos Terminos y Condiciones. Si no esta de acuerdo con alguno de estos terminos, no debe usar la Aplicacion.'),

            _seccion('2. OBJETO DE LA APLICACION',
                'MIBOJO es una plataforma digital que permite a los asociados y clientes de la Cooperativa de Productores Bojo:\n\n'
                    '  - Consultar el catalogo de productos disponibles\n'
                    '  - Realizar pedidos para retiro en tienda o delivery\n'
                    '  - Gestionar su carrito de compras\n'
                    '  - Realizar pagos en efectivo o transferencia\n'
                    '  - Consultar el estado de sus pedidos\n'
                    '  - Acceder a informacion de precios y disponibilidad'),

            _seccion('3. REGISTRO Y CUENTA',
                'Para utilizar la Aplicacion, el Usuario debe proporcionar informacion veraz y actualizada durante el registro, incluyendo:\n\n'
                    '  - Cedula de identidad (Documento de identificacion)\n'
                    '  - Contrasena segura\n'
                    '  - Nombre completo\n'
                    '  - Numero de telefono (WhatsApp)\n'
                    '  - Direccion de entrega\n'
                    '  - Zona de delivery\n\n'
                    'El Usuario es responsable de mantener la confidencialidad de su contrasena y de todas las actividades que ocurran en su cuenta. La Cooperativa no se hace responsable por el uso no autorizado de la cuenta del Usuario.'),

            _seccion('4. PRECIOS Y DISPONIBILIDAD',
                'Todos los precios mostrados en la Aplicacion estan expresados en Bolivares (Bs.) y/o Dolares (USD) segun la tasa de cambio vigente. Los precios pueden variar sin previo aviso. La disponibilidad de productos esta sujeta al stock real en bodega. La Cooperativa se reserva el derecho de limitar cantidades por pedido.'),

            _seccion('5. PEDIDOS Y ENTREGAS',
                'Los pedidos realizados a traves de la Aplicacion estan sujetos a:\n\n'
                    '  - Confirmacion por parte de la Cooperativa\n'
                    '  - Disponibilidad del producto en la sede seleccionada\n'
                    '  - Zonas de delivery habilitadas\n'
                    '  - Horario de atencion de la Cooperativa\n\n'
                    'La Cooperativa no garantiza tiempos de entrega exactos, pero hara esfuerzos razonables para cumplir con los plazos estimados mostrados en la Aplicacion.'),

            _seccion('6. PAGOS',
                'La Aplicacion acepta los siguientes metodos de pago:\n\n'
                    '  - Efectivo (Bolivares o Dolares)\n'
                    '  - Transferencia bancaria\n'
                    '  - Pago movil\n\n'
                    'El Usuario es responsable de verificar los datos de pago antes de confirmar la transaccion. Los pagos en efectivo se confirman al momento del retiro o entrega. Las transferencias deben ser validadas antes de despachar el pedido.'),

            _seccion('7. DEVOLUCIONES Y REEMBOLSOS',
                'Dada la naturaleza de los productos (alimentos y productos agricolas), las devoluciones solo se aceptan en los siguientes casos:\n\n'
                    '  - Producto con defecto de fabricacion o dano en transporte\n'
                    '  - Producto diferente al solicitado\n'
                    '  - Producto vencido\n\n'
                    'Las solicitudes de devolucion deben realizarse dentro de las 24 horas posteriores a la entrega, presentando el numero de pedido y evidencia fotografica.'),

            _seccion('8. USO ACEPTABLE',
                'El Usuario se compromete a:\n\n'
                    '  - No usar la Aplicacion para fines ilegales o no autorizados\n'
                    '  - No intentar acceder a areas restringidas del sistema\n'
                    '  - No interferir con el funcionamiento de la Aplicacion\n'
                    '  - No multiplicar cuentas ni falsificar informacion\n'
                    '  - No realizar pedidos falsos o especulativos'),

            _seccion('9. PRIVACIDAD Y PROTECCION DE DATOS',
                'La Cooperativa recopila y almacena la siguiente informacion del Usuario:\n\n'
                    '  - Datos personales (nombre, cedula, telefono, direccion)\n'
                    '  - Datos de ubicacion (para delivery)\n'
                    '  - Historial de pedidos\n'
                    '  - Informacion del dispositivo (para notificaciones)\n\n'
                    'Esta informacion es utilizada exclusivamente para:\n'
                    '  - Procesar y entregar pedidos\n'
                    '  - Enviar notificaciones sobre el estado del pedido\n'
                    '  - Mejorar el servicio\n'
                    '  - Cumplir con obligaciones legales\n\n'
                    'La Cooperativa NO comparte datos personales con terceros para fines comerciales. El Usuario puede solicitar la eliminacion de sus datos enviando un correo a soporte.'),

            _seccion('10. NOTIFICACIONES',
                'La Aplicacion puede enviar notificaciones push sobre:\n\n'
                    '  - Estado del pedido (recibido, armando, listo, en camino, entregado)\n'
                    '  - Promociones y ofertas especiales\n'
                    '  - Actualizaciones de precios\n'
                    '  - Avisos importantes del servicio\n\n'
                    'El Usuario puede desactivar las notificaciones desde la configuracion de su dispositivo.'),

            _seccion('11. LIMITACION DE RESPONSABILIDAD',
                'La Cooperativa no sera responsable por:\n\n'
                    '  - Interrupciones del servicio por mantenimiento o fallas tecnicas\n'
                    '  - Danos indirectos derivados del uso de la Aplicacion\n'
                    '  - Errores en la informacion de productos (precio, imagen, descripcion)\n'
                    '  - Retrasos en la entrega por causas de fuerza mayor'),

            _seccion('12. MODIFICACIONES',
                'La Cooperativa se reserva el derecho de modificar estos Terminos y Condiciones en cualquier momento. Las modificaciones seran efectivas desde su publicacion en la Aplicacion. El uso continuado de la Aplicacion despues de las modificaciones constituye la aceptacion de los nuevos terminos.'),

            _seccion('13. LEY APLICABLE',
                'Estos Terminos y Condiciones se rigen por las leyes de la Republica Bolivariana de Venezuela. Cualquier controversia sera sometida a los tribunales competentes de la jurisdiccion correspondiente.'),

            _seccion('14. CONTACTO',
                'Para consultas, reclamaciones o solicitudes relacionadas con estos Terminos y Condiciones, puede comunicarse con nosotros a traves de:\n\n'
                    '  - WhatsApp: Linea de soporte de la Cooperativa\n'
                    '  - Correo electronico: soporte@mibojo.com\n'
                    '  - Presenciales: En las instalaciones de la Cooperativa'),

            const SizedBox(height: 32),
            Center(
              child: Text(
                'Cooperativa de Productores Bojo\nRIF: J-XXXXXXXX-X',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(
                  color: inkSoft,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _seccion(String titulo, String contenido) {
    const Color ink = Color(0xFF0F172A);
    const Color inkSoft = Color(0xFF64748B);

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: GoogleFonts.dmSans(
              color: ink,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            contenido,
            style: GoogleFonts.dmSans(
              color: inkSoft,
              fontSize: 13,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
