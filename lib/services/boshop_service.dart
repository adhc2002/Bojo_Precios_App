import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class BoShopService {
  static const String _openRouterKey =
      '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';
  static const String _openRouterUrl =
      'https://openrouter.ai/api/v1/chat/completions';

  static final List<String> _modelosCascada = [
    'nvidia/nemotron-3-ultra-550b-a55b:free',
    'google/gemma-4-31b-it:free',
    'nvidia/nemotron-3.5-lightning:free',
    'inclusionai/ling-3.0-flash-vl:free',
    'nex-agi/nex-n2.5-mini:free',
  ];

  static Future<String> enviarMensaje(
    List<Map<String, String>> paqueteEstructurado,
  ) async {
    String systemPrompt = "";
    List<Map<String, String>> historial = [];

    for (var msg in paqueteEstructurado) {
      if (msg['role'] == 'system') {
        systemPrompt = msg['content'] ?? '';
      } else {
        historial.add({'role': msg['role']!, 'content': msg['content'] ?? ''});
      }
    }

    List<Map<String, String>> messages = [];
    if (systemPrompt.isNotEmpty) {
      messages.add({'role': 'system', 'content': systemPrompt});
    }
    messages.addAll(historial);

    for (final modelo in _modelosCascada) {
      try {
          debugPrint("🧠 Intentando $modelo...");
          final response = await http
              .post(
                Uri.parse(_openRouterUrl),
                headers: {
                  'Authorization': 'Bearer $_openRouterKey',
                  'Content-Type': 'application/json',
                  'HTTP-Referer': 'https://mibojo.app',
                  'X-Title': 'BoShop',
                },
                body: jsonEncode({
                  'model': modelo,
                  'messages': messages,
                  'temperature': 0.7,
                  'max_tokens': 4096,
                }),
              )
              .timeout(const Duration(seconds: 30));

          debugPrint("📡 Status: ${response.statusCode}");

          if (response.statusCode == 200) {
            try {
              final data = jsonDecode(response.body);
              final choices = data['choices'];
              if (choices == null || choices.isEmpty) return _fallbackOffline(historial);
              final choice = choices[0];
              final message = choice['message'];
              if (message == null) return _fallbackOffline(historial);

              String? content = message['content'] as String?;
              if ((content == null || content.isEmpty) &&
                  message['reasoning'] != null) {
                content = message['reasoning'] as String?;
              }

              debugPrint("✅ Éxito con $modelo");
              return content?.trim() ??
                  "No pude generar respuesta. ¿Me repites?";
            } catch (parseError) {
              debugPrint("⚠️ Error parseando JSON: $parseError");
              return _fallbackOffline(historial);
            }
          } else if (response.statusCode == 429) {
            debugPrint("⏳ 429 en $modelo");
            return _fallbackOffline(historial);
          } else {
            debugPrint("⚠️ $modelo HTTP ${response.statusCode}");
            return _fallbackOffline(historial);
          }
        } catch (e) {
          debugPrint("⚠️ $modelo falló: $e");
          return _fallbackOffline(historial);
        }
    }

    // Fallback offline inteligente
    debugPrint("🤖 Usando fallback offline...");
    return _fallbackOffline(historial);
  }

  static String _fallbackOffline(List<Map<String, String>> historial) {
    final ultimoMsg = historial.isNotEmpty
        ? (historial.last['content'] ?? '').toLowerCase()
        : '';

    if (ultimoMsg.contains('hola') || ultimoMsg.contains('buenos') || ultimoMsg.contains('buenas')) {
      return "¡Hola! Soy BoShop, tu asistente de compras. Estoy en modo de baja conectividad, pero puedo ayudarte. ¿Qué estás buscando hoy?";
    }

    if (ultimoMsg.contains('precio') || ultimoMsg.contains('cuánto') || ultimoMsg.contains('costo')) {
      return "No puedo consultar precios en este momento porque estoy sin conexión al servidor. Cuando se restaure, podré darte precios actualizados. Mientras tanto, ¿hay algo más en lo que pueda orientarte?";
    }

    if (ultimoMsg.contains('producto') || ultimoMsg.contains('disponible') || ultimoMsg.contains('hay')) {
      return "No logro conectarme al catálogo en este momento. Te recomiendo revisar la sección de Catálogo en la app para ver los productos disponibles con sus precios.";
    }

    if (ultimoMsg.contains('pedido') || ultimoMsg.contains('orden') || ultimoMsg.contains('comprar')) {
      return "No puedo procesar pedidos ahora mismo. Para hacer tu pedido, puedes escribirnos al WhatsApp de atención al cliente. ¿Necesitas el número?";
    }

    if (ultimoMsg.contains('whatsapp') || ultimoMsg.contains('número') || ultimoMsg.contains('contacto')) {
      return "Puedes contactarnos por WhatsApp desde la sección de Contacto en la app. Ahí están todos los números disponibles para atención al cliente.";
    }

    if (ultimoMsg.contains('ayuda') || ultimoMsg.contains('help') || ultimoMsg.contains('no entiendo')) {
      return "Estoy en modo de baja conectividad, pero puedo ayudarte con:\n\n• Información sobre productos\n• Precios y disponibilidad\n• Realizar pedidos\n• Contactar soporte\n\n¿Qué necesitas?";
    }

    if (ultimoMsg.contains('gracias') || ultimoMsg.contains('perfecto') || ultimoMsg.contains('genial')) {
      return "¡De nada! Estaré de vuelta con todas mis funciones pronto. Si necesitas algo más, aquí estoy. 😊";
    }

    return "Estoy teniendo problemas de conexión con el servidor. No puedo darte información detallada ahora, pero puedo orientarte. Intenta de nuevo en unos minutos o escríbenos al WhatsApp. ¿Hay algo específico que necesites?";
  }
}
