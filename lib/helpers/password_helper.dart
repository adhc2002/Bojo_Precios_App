import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Genera el hash SHA256 de una contraseña, normalizando espacios al inicio/fin.
/// ÚNICA fuente de verdad para crear y verificar contraseñas de clientes.
String hashPassword(String password) =>
    sha256.convert(utf8.encode(password.trim())).toString();
