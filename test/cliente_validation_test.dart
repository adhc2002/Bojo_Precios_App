import 'package:app_bojo/helpers/cliente_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('requiere dos nombres y dos apellidos', () {
    expect(ClienteValidation.nombreCompleto('Ana Pérez'), isNotNull);
    expect(
      ClienteValidation.nombreCompleto('Ana María Pérez González'),
      isNull,
    );
  });
  test('normaliza y valida identificador', () {
    expect(ClienteValidation.normalizarUsuario('  Ana.Perez  '), 'ana.perez');
    expect(ClienteValidation.usuario('Ana Perez'), isNotNull);
    expect(ClienteValidation.usuario('ana_perez.01'), isNull);
  });
}
