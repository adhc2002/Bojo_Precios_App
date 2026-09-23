import 'package:cloud_firestore/cloud_firestore.dart';

class CajaApertura {
  final String? id;
  final String socioId;
  final String socioNombre;
  final String sede;
  final DateTime fechaApertura;
  final double saldoInicialBs;
  final String estado;
  final String? observacionesApertura;

  final DateTime? fechaCierre;
  final double? totalVentasBs;
  final int? totalPedidos;
  final double? saldoRealBs;
  final double? diferenciaBs;
  final String? observacionesCierre;

  CajaApertura({
    this.id,
    required this.socioId,
    required this.socioNombre,
    required this.sede,
    required this.fechaApertura,
    required this.saldoInicialBs,
    this.estado = 'abierta',
    this.observacionesApertura,
    this.fechaCierre,
    this.totalVentasBs,
    this.totalPedidos,
    this.saldoRealBs,
    this.diferenciaBs,
    this.observacionesCierre,
  });

  double get saldoEsperadoBs => saldoInicialBs + (totalVentasBs ?? 0);

  Map<String, dynamic> toMap() {
    return {
      'socio_id': socioId,
      'socio_nombre': socioNombre,
      'sede': sede,
      'fecha_apertura': Timestamp.fromDate(fechaApertura),
      'saldo_inicial_bs': saldoInicialBs,
      'estado': estado,
      'observaciones_apertura': observacionesApertura,
      'fecha_cierre': fechaCierre != null ? Timestamp.fromDate(fechaCierre!) : null,
      'total_ventas_bs': totalVentasBs,
      'total_pedidos': totalPedidos,
      'saldo_real_bs': saldoRealBs,
      'diferencia_bs': diferenciaBs,
      'observaciones_cierre': observacionesCierre,
    };
  }

  factory CajaApertura.fromMap(Map<String, dynamic> map, {String? id}) {
    return CajaApertura(
      id: id ?? map['id'],
      socioId: map['socio_id'] ?? '',
      socioNombre: map['socio_nombre'] ?? '',
      sede: map['sede'] ?? 'Sanare',
      fechaApertura: map['fecha_apertura'] is Timestamp
          ? (map['fecha_apertura'] as Timestamp).toDate()
          : DateTime.now(),
      saldoInicialBs: (map['saldo_inicial_bs'] ?? 0).toDouble(),
      estado: map['estado'] ?? 'abierta',
      observacionesApertura: map['observaciones_apertura'],
      fechaCierre: map['fecha_cierre'] is Timestamp
          ? (map['fecha_cierre'] as Timestamp).toDate()
          : null,
      totalVentasBs: map['total_ventas_bs'] != null
          ? (map['total_ventas_bs'] as num).toDouble()
          : null,
      totalPedidos: map['total_pedidos'],
      saldoRealBs: map['saldo_real_bs'] != null
          ? (map['saldo_real_bs'] as num).toDouble()
          : null,
      diferenciaBs: map['diferencia_bs'] != null
          ? (map['diferencia_bs'] as num).toDouble()
          : null,
      observacionesCierre: map['observaciones_cierre'],
    );
  }
}
