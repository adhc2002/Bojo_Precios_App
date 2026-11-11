class ClienteValidation {
  static String normalizarUsuario(String valor) => valor.trim().toLowerCase();

  static String? cedula(String valor) {
    final limpia = valor.replaceAll(RegExp(r'\s+'), '');
    if (!RegExp(r'^\d{6,10}$').hasMatch(limpia)) {
      return 'La cédula debe tener entre 6 y 10 números.';
    }
    return null;
  }

  static String? nombreCompleto(String valor) {
    final partes = valor
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.length < 4) {
      return 'Escribe tus dos nombres y dos apellidos.';
    }
    if (partes.any((p) => p.length < 2)) {
      return 'Revisa el nombre completo.';
    }
    return null;
  }

  static String? nombresApellidos(String nombres, String apellidos) {
    if (nombres
            .trim()
            .split(RegExp(r'\s+'))
            .where((p) => p.length >= 2)
            .length <
        1) {
      return 'Escribe al menos un nombre válido.';
    }
    if (apellidos
            .trim()
            .split(RegExp(r'\s+'))
            .where((p) => p.length >= 2)
            .length <
        1) {
      return 'Escribe al menos un apellido válido.';
    }
    return null;
  }

  static String? usuario(String valor) {
    if (!RegExp(r'^[a-z0-9._]{4,20}$').hasMatch(normalizarUsuario(valor))) {
      return 'Usa 4 a 20 caracteres: letras, números, punto o guion bajo.';
    }
    return null;
  }
}
