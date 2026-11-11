import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class FotoPerfilService {
  static const _cloudName = 'dts6ffc64';
  static const _uploadPreset = 'bojo_productos';
  final _picker = ImagePicker();

  Future<XFile?> seleccionar() => _picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: 900,
    maxHeight: 900,
    imageQuality: 85,
  );

  Future<String?> subir(XFile archivo) async {
    final bytes = await archivo.readAsBytes();
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw StateError('La foto debe pesar menos de 5 MB.');
    }
    final solicitud =
        http.MultipartRequest(
            'POST',
            Uri.parse(
              'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
            ),
          )
          ..fields['upload_preset'] = _uploadPreset
          ..files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: archivo.name),
          );
    final respuesta = await solicitud.send().timeout(
      const Duration(seconds: 30),
    );
    if (respuesta.statusCode != 200) {
      throw StateError('No se pudo subir la foto.');
    }
    final cuerpo = await http.Response.fromStream(respuesta);
    final url = RegExp(
      r'"secure_url"\s*:\s*"([^"]+)"',
    ).firstMatch(cuerpo.body)?.group(1);
    if (url == null || !url.startsWith('https://')) {
      throw StateError('La respuesta de la foto no es válida.');
    }
    return url.replaceAll(r'\/', '/');
  }
}
