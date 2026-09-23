/// Normaliza un celular para wa.me.
/// - `04240001234` → `584240001234`
/// - `4240001234` → `584240001234`
/// - `+58 4240001234` / `584240001234` → se mantiene
String normalizarTelefonoWhatsApp(String celular) {
  String digits = celular.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';

  if (digits.startsWith('58') && digits.length >= 12) {
    return digits;
  }
  if (digits.startsWith('0')) {
    return '58${digits.substring(1)}';
  }
  if (digits.length == 10) {
    return '58$digits';
  }
  return digits;
}
