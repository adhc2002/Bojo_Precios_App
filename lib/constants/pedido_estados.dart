enum PedidoEstado {
  borrador,
  enviado,
  pagoPendiente,
  pagoEnVerificacion,
  pagoConfirmado,
  preparando,
  preparado,
  procesadoEnCaja,
  listoParaRetiro,
  asignadoADelivery,
  enRuta,
  llegoAlDestino,
  entregado,
  finalizado,
  cancelado,
  pagoRechazado,
}

enum EstadoPago {
  pendiente,
  reportado,
  enVerificacion,
  confirmado,
  rechazado,
}

enum EstadoReembolso {
  ninguno,
  pendiente,
  procesado,
  reembolsado,
}

enum MetodoPago {
  transferencia,
  efectivo,
}

enum MonedaEfectivo {
  bs,
  usd,
}

enum TipoPedido {
  apartado,
  delivery,
}

enum ItemEstado {
  pendiente,
  preparado,
  faltante,
}

enum MotivoFaltante {
  agotado,
  danado,
  vencido,
  otro,
}

class PedidoEstados {
  PedidoEstados._();

  static const Map<PedidoEstado, String> nombres = {
    PedidoEstado.borrador: 'Borrador',
    PedidoEstado.enviado: 'Enviado',
    PedidoEstado.pagoPendiente: 'Pago Pendiente',
    PedidoEstado.pagoEnVerificacion: 'Pago en Verificación',
    PedidoEstado.pagoConfirmado: 'Pago Confirmado',
    PedidoEstado.preparando: 'Preparando Pedido',
    PedidoEstado.preparado: 'Pedido Preparado',
    PedidoEstado.procesadoEnCaja: 'Procesado en Caja',
    PedidoEstado.listoParaRetiro: 'Listo para Retiro',
    PedidoEstado.asignadoADelivery: 'Asignado a Delivery',
    PedidoEstado.enRuta: 'En Ruta',
    PedidoEstado.entregado: 'Entregado',
    PedidoEstado.finalizado: 'Finalizado',
    PedidoEstado.cancelado: 'Cancelado',
    PedidoEstado.pagoRechazado: 'Pago Rechazado',
  };

  static const Map<PedidoEstado, String> iconos = {
    PedidoEstado.borrador: '📝',
    PedidoEstado.enviado: '📤',
    PedidoEstado.pagoPendiente: '🟡',
    PedidoEstado.pagoEnVerificacion: '🟠',
    PedidoEstado.pagoConfirmado: '🟣',
    PedidoEstado.preparando: '🛒',
    PedidoEstado.preparado: '🟢',
    PedidoEstado.procesadoEnCaja: '🧾',
    PedidoEstado.listoParaRetiro: '🟢',
    PedidoEstado.asignadoADelivery: '🛵',
    PedidoEstado.enRuta: '🚚',
    PedidoEstado.entregado: '✅',
    PedidoEstado.finalizado: '🏁',
    PedidoEstado.cancelado: '❌',
    PedidoEstado.pagoRechazado: '🚫',
  };

  static const List<PedidoEstado> flujoApartado = [
    PedidoEstado.pagoPendiente,
    PedidoEstado.pagoEnVerificacion,
    PedidoEstado.pagoConfirmado,
    PedidoEstado.preparando,
    PedidoEstado.preparado,
    PedidoEstado.procesadoEnCaja,
    PedidoEstado.listoParaRetiro,
    PedidoEstado.entregado,
    PedidoEstado.finalizado,
  ];

  static const List<PedidoEstado> flujoDelivery = [
    PedidoEstado.pagoPendiente,
    PedidoEstado.pagoEnVerificacion,
    PedidoEstado.pagoConfirmado,
    PedidoEstado.preparando,
    PedidoEstado.preparado,
    PedidoEstado.procesadoEnCaja,
    PedidoEstado.asignadoADelivery,
    PedidoEstado.enRuta,
    PedidoEstado.llegoAlDestino,
    PedidoEstado.entregado,
    PedidoEstado.finalizado,
  ];

  static const Map<PedidoEstado, List<PedidoEstado>> transiciones = {
    PedidoEstado.borrador: [PedidoEstado.enviado, PedidoEstado.cancelado],
    PedidoEstado.enviado: [PedidoEstado.pagoPendiente, PedidoEstado.cancelado],
    PedidoEstado.pagoPendiente: [
      PedidoEstado.pagoEnVerificacion,
      PedidoEstado.cancelado,
    ],
    PedidoEstado.pagoEnVerificacion: [
      PedidoEstado.pagoConfirmado,
      PedidoEstado.pagoRechazado,
      PedidoEstado.cancelado,
    ],
    PedidoEstado.pagoConfirmado: [
      PedidoEstado.preparando,
      PedidoEstado.cancelado,
    ],
    PedidoEstado.preparando: [PedidoEstado.preparado, PedidoEstado.cancelado],
    PedidoEstado.preparado: [PedidoEstado.procesadoEnCaja, PedidoEstado.cancelado],
    PedidoEstado.procesadoEnCaja: [
      PedidoEstado.listoParaRetiro,
      PedidoEstado.asignadoADelivery,
    ],
    PedidoEstado.listoParaRetiro: [
      PedidoEstado.entregado,
      PedidoEstado.cancelado,
    ],
    PedidoEstado.asignadoADelivery: [PedidoEstado.enRuta, PedidoEstado.entregado],
    PedidoEstado.enRuta: [PedidoEstado.llegoAlDestino, PedidoEstado.entregado],
    PedidoEstado.llegoAlDestino: [PedidoEstado.entregado],
    PedidoEstado.entregado: [PedidoEstado.finalizado],
    PedidoEstado.finalizado: [],
    PedidoEstado.cancelado: [],
    PedidoEstado.pagoRechazado: [
      PedidoEstado.pagoPendiente,
      PedidoEstado.cancelado,
    ],
  };

  static bool esTransicionValida(
    PedidoEstado actual,
    PedidoEstado siguiente,
  ) {
    return transiciones[actual]?.contains(siguiente) ?? false;
  }

  /// Convierte estados usados por la versión anterior del flujo.
  /// Se mantiene para que pedidos antiguos no desaparezcan del centro de control.
  static String normalizarEstadoLegacy(
    dynamic raw, {
    String? tipo,
  }) {
    final valor = (raw ?? '').toString().trim();

    switch (valor) {
      case 'en_espera':
        return PedidoEstado.pagoEnVerificacion.name;
      case 'armando_bolsa':
        return PedidoEstado.preparando.name;
      case 'listo':
      case 'listo_retiro':
        return tipo == TipoPedido.delivery.name
            ? PedidoEstado.asignadoADelivery.name
            : PedidoEstado.listoParaRetiro.name;
      case 'en_camino':
        return PedidoEstado.enRuta.name;
      default:
        return valor;
    }
  }

  static PedidoEstado fromRaw(
    dynamic raw, {
    String? tipo,
  }) {
    final normalized = normalizarEstadoLegacy(raw, tipo: tipo);
    return PedidoEstado.values.firstWhere(
      (e) => e.name == normalized,
      orElse: () => PedidoEstado.pagoPendiente,
    );
  }

  static String label(dynamic raw, {String? tipo}) {
    final estado = fromRaw(raw, tipo: tipo);
    return nombres[estado] ?? estado.name;
  }
}
