import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TerminosScreen extends StatelessWidget {
  final bool mostrarAccionAceptar;

  const TerminosScreen({super.key, this.mostrarAccionAceptar = false});

  static const _secciones = <(String, String)>[
    (
      '1. Quién presta el servicio',
      'Mi Bojó es una plataforma operada por la Asociación Civil Agro Servicios Unión de Productores Bojo, identificada con el RIF J-30329479-0 (en adelante, «la Asociación»). La aplicación permite consultar productos y gestionar solicitudes de compra, retiro en sede y delivery, de acuerdo con la disponibilidad publicada.',
    ),
    (
      '2. Aceptación y alcance',
      'Al crear una cuenta o utilizar las funciones que requieren registro, confirmas que leíste estos términos y aceptas las condiciones descritas. Si no estás de acuerdo, puedes dejar de usar esas funciones. La consulta del catálogo público no requiere una cuenta.',
    ),
    (
      '3. Cuenta y seguridad',
      'Debes suministrar información correcta, vigente y propia. Eres responsable de mantener en secreto tu contraseña y de avisarnos si sospechas que alguien accedió a tu cuenta. No compartas códigos de acceso ni intentes utilizar la cuenta de otra persona. La Asociación podrá solicitar la verificación de datos cuando sea necesaria para atender un pedido.',
    ),
    (
      '4. Catálogo, precios y disponibilidad',
      'Las fotografías son referenciales y pueden existir variaciones naturales de tamaño, peso, color o presentación. El precio, la unidad de venta y la disponibilidad se confirman al preparar el pedido. Si un producto se agota o cambia de precio antes de la confirmación, te informaremos y podrás aceptar el ajuste o retirar ese producto del pedido. No se cobrará un cambio que no hayas aceptado.',
    ),
    (
      '5. Pedidos y confirmación',
      'Enviar un pedido constituye una solicitud, no una confirmación de inventario ni de entrega. El pedido queda sujeto a la aceptación de la caja o del equipo responsable, a la disponibilidad de los productos y a la validación del pago cuando corresponda. La aplicación mostrará el estado del pedido y cualquier ajuste que debas aprobar.',
    ),
    (
      '6. Retiro y delivery',
      'El retiro se realiza en la sede seleccionada y según el horario e instrucciones informados por el equipo. El delivery solo se ofrece en zonas habilitadas y cuando exista capacidad operativa. Una zona sugerida durante el registro no significa que ya esté cubierta: la Asociación debe revisarla y habilitarla. La tarifa de delivery y los cargos adicionales aplicables se mostrarán antes de confirmar. Los tiempos son estimados y pueden variar por disponibilidad, clima, tránsito u otras circunstancias fuera del control razonable de la Asociación.',
    ),
    (
      '7. Formas de pago',
      'La aplicación puede ofrecer pago móvil, transferencia, efectivo o pago por punto al retirar en sede, según la operación disponible. Revisa el método, el monto y los datos del destinatario antes de pagar. No envíes dinero a cuentas distintas de las que aparezcan en la aplicación o que el personal autorizado confirme por los canales oficiales. Una transferencia queda pendiente hasta que el equipo la verifique; conserva el comprobante y el número de referencia. Los métodos marcados «Próximamente» aún no están disponibles y no pueden utilizarse.',
    ),
    (
      '8. Cancelaciones, faltantes y reclamos',
      'Si un producto no está disponible, el equipo te informará las alternativas antes de cerrar la preparación. Para reportar un error, faltante, daño o diferencia en tu pedido, utiliza las opciones de ayuda de la aplicación o comunícate con la sede que lo atendió, indicando el código del pedido y aportando la información necesaria. Cada caso se revisará de forma individual, de acuerdo con la normativa aplicable y la naturaleza del producto. Estos términos no eliminan los derechos que te otorga la ley.',
    ),
    (
      '9. Datos personales y ubicación',
      'La Asociación utiliza los datos que proporcionas —como identificación, nombre, teléfono, dirección, zona y ubicación cuando la compartes— para crear y proteger tu cuenta, coordinar pedidos, entregas, pagos, atención y notificaciones operativas. La ubicación precisa solo se solicita cuando hace falta para la entrega o cuando tú decides compartirla. El acceso a la información se limita al personal que la necesita para prestar el servicio y cumplir obligaciones legales. No vendemos tus datos personales. Puedes solicitar la actualización o revisión de tus datos por los canales oficiales de atención de la Asociación.',
    ),
    (
      '10. Uso adecuado',
      'Te comprometes a usar la aplicación de manera lícita, no realizar pedidos falsos, no suplantar a otra persona, no interferir con el servicio ni intentar acceder a información o funciones para las que no tienes autorización. La Asociación puede restringir temporalmente una cuenta cuando sea necesario investigar un uso indebido o proteger a sus usuarios, procurando informarte cuando sea posible.',
    ),
    (
      '11. Servicio y cambios',
      'La aplicación puede estar temporalmente fuera de servicio por mantenimiento, conectividad o causas ajenas a la Asociación. Procuraremos mantener la información actualizada y corregir errores cuando se detecten. Podemos modificar estas condiciones para reflejar cambios del servicio o de la normativa; publicaremos la versión vigente en la aplicación. Los cambios sustanciales se comunicarán por los medios disponibles.',
    ),
    (
      '12. Legislación y atención',
      'Estos términos se interpretan de conformidad con las leyes de la República Bolivariana de Venezuela. Para consultas, solicitudes sobre tus datos o reclamos relacionados con un pedido, comunícate con la Asociación a través de los canales oficiales publicados en la aplicación o en sus sedes.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0F172A);
    const inkSoft = Color(0xFF64748B);
    const green = Color(0xFF2E7D32);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F7F2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Volver',
          icon: const Icon(Icons.arrow_back_rounded, color: ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Términos y condiciones',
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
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
                    child: const Icon(
                      Icons.description_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'MI BOJÓ',
                    style: GoogleFonts.philosopher(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: ink,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'Información clara para comprar y recibir tus pedidos.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.dmSans(color: inkSoft, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 28),
                for (final seccion in _secciones)
                  _seccion(seccion.$1, seccion.$2),
                if (mostrarAccionAceptar) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: Text(
                        'HE LEÍDO Y ACEPTO LOS TÉRMINOS',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                Center(
                  child: Text(
                    'Asociación Civil Agro Servicios Unión de Productores Bojo\nRIF: J-30329479-0',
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
        ),
      ),
    );
  }

  Widget _seccion(String titulo, String contenido) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: GoogleFonts.dmSans(
            color: const Color(0xFF0F172A),
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          contenido,
          style: GoogleFonts.dmSans(
            color: const Color(0xFF64748B),
            fontSize: 13,
            height: 1.65,
          ),
        ),
      ],
    ),
  );
}
