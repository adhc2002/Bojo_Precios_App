import 'dart:io';

import 'package:app_bojo/helpers/imagen_helper.dart';

void main() {
  final casos = <String, String>{
    'https://res.cloudinary.com/dts6ffc64/image/upload/v1794081425/ilp9n7q5v0l6xsou1fne.png':
        'https://res.cloudinary.com/dts6ffc64/image/upload/w_1200,q_auto,f_auto/v1794081425/ilp9n7q5v0l6xsou1fne.png',
    'https://res.cloudinary.com/dts6ffc64/image/upload/v1794051718/ftlxvuutlnrnnhssqfaa.png':
        'https://res.cloudinary.com/dts6ffc64/image/upload/w_1200,q_auto,f_auto/v1794051718/ftlxvuutlnrnnhssqfaa.png',
    'https://res.cloudinary.com/dts6ffc64/image/upload/foto_perfil_2024.png':
        'https://res.cloudinary.com/dts6ffc64/image/upload/w_1200,q_auto,f_auto/foto_perfil_2024.png',
    'https://res.cloudinary.com/dts6ffc64/image/upload/w_300,q_auto/foto.png':
        'https://res.cloudinary.com/dts6ffc64/image/upload/w_300,q_auto/foto.png',
    'https://res.cloudinary.com/dts6ffc64/image/upload/t_mini/v1/foto.png':
        'https://res.cloudinary.com/dts6ffc64/image/upload/t_mini/v1/foto.png',
    'https://images.unsplash.com/photo-1595841696677?q=80&w=800':
        'https://images.unsplash.com/photo-1595841696677?q=80&w=800',
    '': '',
  };

  var fallos = 0;
  casos.forEach((entrada, esperado) {
    final obtenido = urlImagenOptimizada(entrada);
    final ok = obtenido == esperado;
    if (!ok) fallos++;
    stdout.writeln('${ok ? 'OK  ' : 'FALLA'}  $entrada');
    if (!ok) {
      stdout.writeln('        esperado: $esperado');
      stdout.writeln('        obtenido: $obtenido');
    }
  });

  // Idempotencia: aplicar dos veces debe dar el mismo resultado.
  final una = urlImagenOptimizada(
    'https://res.cloudinary.com/dts6ffc64/image/upload/v1/foto.png',
  );
  final dos = urlImagenOptimizada(una);
  final idempotente = una == dos;
  if (!idempotente) fallos++;
  stdout.writeln('${idempotente ? 'OK  ' : 'FALLA'}  idempotente');

  // Debe respetar el ancho máximo pedido.
  final ancho = urlImagenOptimizada(
    'https://res.cloudinary.com/dts6ffc64/image/upload/v1/foto.png',
    anchoMax: 600,
  );
  final okAncho = ancho.contains('w_600');
  if (!okAncho) fallos++;
  stdout.writeln('${okAncho ? 'OK  ' : 'FALLA'}  anchoMax=600 -> $ancho');

  stdout.writeln('');
  stdout.writeln(fallos == 0 ? 'TODO OK' : '$fallos FALLOS');
}
