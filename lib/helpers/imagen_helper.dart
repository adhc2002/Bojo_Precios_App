/// Optimiza las URLs de imágenes de Cloudinary para que carguen rápido.
///
/// Las imágenes que se suben desde la app (banners, fotos de perfil,
/// comprobantes) se guardan en Cloudinary tal cual salen de la cámara,
/// muchas veces de varios megabytes. Sin transformación, la web tiene que
/// bajar el archivo completo antes de pintarlo.
///
/// Esta función inserta una transformación de entrega en la URL para que
/// Cloudinary devuelva la imagen redimensionada y comprimida. El archivo
/// original no se toca: solo cambia lo que se sirve.
///
/// Ejemplo:
/// `.../image/upload/v123/foto.png`
/// se convierte en
/// `.../image/upload/w_1200,q_auto,f_auto/v123/foto.png`
///
/// Las URLs que no son de Cloudinary (por ejemplo las de Unsplash) o que ya
/// llevan una transformación se devuelven tal cual, así que es seguro
/// aplicarla en cualquier sitio donde se pinte una imagen.
String urlImagenOptimizada(String url, {int anchoMax = 1200}) {
  if (url.isEmpty) return url;
  if (!url.contains('res.cloudinary.com')) return url;

  const marca = '/upload/';
  final inicio = url.indexOf(marca);
  if (inicio < 0) return url;

  // Si el primer trozo después de /upload/ es una transformación
  // (w_1200, q_auto, t_miniatura, c_fill...) no hay que meter otra encima.
  // Se distingue del nombre del archivo porque la transformación no lleva
  // punto y el nombre del archivo sí (foto_perfil.png).
  final despues = url.substring(inicio + marca.length);
  final fin = despues.indexOf('/');
  final primerTrozo = fin < 0 ? despues : despues.substring(0, fin);
  final yaTransformada =
      primerTrozo.contains(',') ||
      (!primerTrozo.contains('.') &&
          RegExp(r'^[a-zA-Z]{1,4}_').hasMatch(primerTrozo));
  if (yaTransformada) return url;

  final transformacion = 'w_$anchoMax,q_auto,f_auto';
  final corte = inicio + marca.length;
  return '${url.substring(0, corte)}$transformacion/${url.substring(corte)}';
}
