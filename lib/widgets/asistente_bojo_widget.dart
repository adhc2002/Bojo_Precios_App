import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../helpers/imagen_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:rive/rive.dart' hide RadialGradient, LinearGradient;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../models/producto.dart';
import '../../services/boshop_service.dart';

class AsistenteBojoWidget extends StatefulWidget {
  final double presupuesto;
  final double gastado;
  final double tasaDolar;
  final int itemsEnCarrito;
  final List<Producto> inventario;
  final Map<String, double> carritoActivo;
  final VoidCallback onTapPresupuesto;
  final VoidCallback onVerCarrito;
  final void Function(String id, double cantidad)? onModificarCarrito;
  final bool esModoOscuro;
  final Color colorPrimario;
  final Color colorSecundario;
  final Color colorTextoP;
  final Color colorTextoS;
  final String fuente;

  const AsistenteBojoWidget({
    super.key,
    required this.presupuesto,
    required this.gastado,
    required this.tasaDolar,
    required this.itemsEnCarrito,
    required this.inventario,
    required this.carritoActivo,
    required this.onTapPresupuesto,
    required this.onVerCarrito,
    this.onModificarCarrito,
    required this.esModoOscuro,
    required this.colorPrimario,
    required this.colorSecundario,
    required this.colorTextoP,
    required this.colorTextoS,
    required this.fuente,
  });

  @override
  State<AsistenteBojoWidget> createState() => _AsistenteBojoWidgetState();
}

class _AsistenteBojoWidgetState extends State<AsistenteBojoWidget> {
  final TextEditingController _chatCtrl = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<Map<String, String>> _historialDialogoPuro = [];
  final ValueNotifier<List<Map<String, dynamic>>> _chatNotifier = ValueNotifier(
    [],
  );
  final ValueNotifier<bool> _pensandoNotifier = ValueNotifier(false);

  bool _chatIniciado = false;

  String _adnPrincipal = "";

  Timer? _timerConsejos;
  Timer? _typewriterTimer;
  String _consejoActual = "¡Epa! Aquí estoy para ayudarte...";
  bool _mostrarBurbuja = false;
  List<String> _consejosGenerados = [];
  int _indiceConsejo = 0;

  StateMachineController? _riveController;
  SMINumber? _inputBody,
      _inputBgColor,
      _inputMouth,
      _inputSize,
      _inputHair,
      _inputEyes;
  SMIBool? _inputStill;

  @override
  void initState() {
    super.initState();
    _pensarConsejosEducativos();
  }

  void _onRiveInit(Artboard artboard) {
    _riveController = StateMachineController.fromArtboard(
      artboard,
      'State Machine 1',
    );
    if (_riveController != null) {
      artboard.addController(_riveController!);
      _inputBody = _riveController!.findInput<double>('Body') as SMINumber?;
      _inputBgColor =
          _riveController!.findInput<double>('BgColor') as SMINumber?;
      _inputMouth = _riveController!.findInput<double>('Mouth') as SMINumber?;
      _inputSize = _riveController!.findInput<double>('Size') as SMINumber?;
      _inputHair = _riveController!.findInput<double>('Hair') as SMINumber?;
      _inputEyes = _riveController!.findInput<double>('Eyes') as SMINumber?;
      _inputStill = _riveController!.findInput<bool>('still') as SMIBool?;
    }
  }

  void _actualizarEmocionesAvatar(bool excedido, double porcentaje) {
    if (_riveController == null) return;
    _inputBgColor?.value = 3;
    _inputHair?.value = 1;
    if (excedido) {
      _inputBody?.value = 0;
      _inputMouth?.value = 2;
      _inputEyes?.value = 2;
      _inputSize?.value = 2;
      _inputStill?.value = true;
    } else if (porcentaje >= 0.65) {
      _inputBody?.value = 3;
      _inputMouth?.value = 1;
      _inputEyes?.value = 1;
      _inputSize?.value = 1;
      _inputStill?.value = false;
    } else {
      _inputBody?.value = 2;
      _inputMouth?.value = 0;
      _inputEyes?.value = 0;
      _inputSize?.value = 0;
      _inputStill?.value = false;
    }
  }

  void _onChatRiveInit(Artboard artboard) {
    var ctrl = StateMachineController.fromArtboard(artboard, 'State Machine 1');
    if (ctrl != null) {
      artboard.addController(ctrl);
      var body = ctrl.findInput<double>('Body') as SMINumber?;
      var bgColor = ctrl.findInput<double>('BgColor') as SMINumber?;
      var mouth = ctrl.findInput<double>('Mouth') as SMINumber?;
      var size = ctrl.findInput<double>('Size') as SMINumber?;
      var hair = ctrl.findInput<double>('Hair') as SMINumber?;
      var eyes = ctrl.findInput<double>('Eyes') as SMINumber?;
      var still = ctrl.findInput<bool>('still') as SMIBool?;

      bool configurado = widget.presupuesto > 0;
      double porcentaje = configurado
          ? (widget.gastado / widget.presupuesto).clamp(0.0, 1.0)
          : 0.0;
      bool excedido = configurado && (widget.gastado > widget.presupuesto);

      bgColor?.value = 3;
      hair?.value = 1;
      if (excedido) {
        body?.value = 0;
        mouth?.value = 2;
        eyes?.value = 2;
        size?.value = 2;
        still?.value = true;
      } else if (porcentaje >= 0.65) {
        body?.value = 3;
        mouth?.value = 1;
        eyes?.value = 1;
        size?.value = 1;
        still?.value = false;
      } else {
        body?.value = 2;
        mouth?.value = 0;
        eyes?.value = 0;
        size?.value = 0;
        still?.value = false;
      }
    }
  }

  Future<void> _pensarConsejosEducativos() async {
    final hora = DateTime.now().hour;
    final tieneCarrito = widget.itemsEnCarrito > 0;
    final porcentaje = widget.presupuesto > 0
        ? (widget.gastado / widget.presupuesto).clamp(0.0, 1.0)
        : 0.0;
    final casiExcedido = porcentaje >= 0.8;

    List<String> tipsBase = _generarTipsPorContexto(
      hora: hora,
      tieneCarrito: tieneCarrito,
      casiExcedido: casiExcedido,
      itemsEnCarrito: widget.itemsEnCarrito,
      presupuesto: widget.presupuesto,
      gastado: widget.gastado,
    );

    try {
      String contextoExtra = '';
      if (tieneCarrito) {
        contextoExtra =
            'El cliente ya tiene ${widget.itemsEnCarrito} productos en su canasta.';
      }
      if (casiExcedido) {
        contextoExtra +=
            ' Su presupuesto está al ${(porcentaje * 100).round()}%, casi se le acabta.';
      }

      List<Map<String, String>> paquetePrompt = [
        {
          'role': 'system',
          'content':
              'Eres BoShop, asistente de mercado de la Asociación Civil Productores Bojó (Sanare, Lara). '
              'Hablas con jerga larense natural y cálida. Eres breve (máximo 15 palabras por consejo). '
              'Nunca saludes con "Hola", sé directo y útil.',
        },
        {
          'role': 'user',
          'content':
              'Genera EXACTAMENTE 5 consejos contextuales para un cliente en una tienda de productos. '
              'Hora actual: $hora:00. '
              '$contextoExtra '
              'Sepáralos con "|". '
              'Temas: recomendaciones de productos, tips de ahorro, ideas de recetas, sugerencias de combo. '
              'NO uses introducciones robóticas. Sé natural y servicial.',
        },
      ];
      String respuestaIA = await BoShopService.enviarMensaje(paquetePrompt);
      if (mounted && respuestaIA.contains('|')) {
        setState(
          () => _consejosGenerados = respuestaIA
              .split('|')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty && e.length < 80)
              .toList(),
        );
      }
    } catch (e) {
      _consejosGenerados = tipsBase;
    }

    if (_consejosGenerados.isEmpty) {
      _consejosGenerados = tipsBase;
    }

    _mostrarNuevoConsejo();
    _timerConsejos?.cancel();
    _timerConsejos = Timer.periodic(const Duration(seconds: 20), (timer) {
      _mostrarNuevoConsejo();
    });
  }

  List<String> _generarTipsPorContexto({
    required int hora,
    required bool tieneCarrito,
    required bool casiExcedido,
    required int itemsEnCarrito,
    required double presupuesto,
    required double gastado,
  }) {
    List<String> tips = [];

    if (casiExcedido) {
      final restante = (presupuesto - gastado).clamp(0.0, double.infinity);
      tips.add(
        '⚠️ Te quedan \$${restante.toStringAsFixed(2)}. ¡Cuidadito compita!',
      );
      tips.add('Echa un ojo a lo que llevas, que el presupuesto aprieta 📊');
    }

    if (tieneCarrito) {
      tips.add('Llevas $itemsEnCarrito productos. ¿Seguimos o ya estamos listos? 🛒');
      tips.add('¿Quieres agregar algo más o revisamos la cuenta? 🧾');
    }

    if (hora >= 6 && hora < 10) {
      tips.add('¡Buenos días! ¿Qué vamos a preparar para el almuerzo? 🍳');
      tips.add('Hora del desayuno, ¿pan o algo más pesado? 🍞');
    } else if (hora >= 10 && hora < 14) {
      tips.add('¿Ya tienes todo para el almuerzo? Te ayudo 🍽️');
      tips.add('Armando el almuerzo? Pídeme harinas, verduras o lo que necesites 🥬');
    } else if (hora >= 14 && hora < 18) {
      tips.add('Hora de la merienda, ¿galletas o algo dulce? 🍪');
      tips.add('¿Qué tal un snack para la tarde? 🧃');
    } else if (hora >= 18 && hora < 22) {
      tips.add('¿Cena ligera o algo más sustancioso? 🌙');
      tips.add('Para la cena, ¿ensalada o algo rápido? 🥗');
    } else {
      tips.add('¡Epa! Aquí estoy para lo que necesites 🛒');
      tips.add('¿Qué buscamos hoy? Pídeme y te lo busco 🤖');
    }

    tips.addAll([
      'Te saco la cuenta completica al precio justo. 📝',
      '¿Necesitas algo específico? Escríbeme y lo busco 🔍',
    ]);

    return tips;
  }

  void _mostrarNuevoConsejo() {
    if (!mounted || _consejosGenerados.isEmpty) return;
    setState(() {
      _consejoActual = _consejosGenerados[_indiceConsejo];
      _indiceConsejo = (_indiceConsejo + 1) % _consejosGenerados.length;
      _mostrarBurbuja = true;
      _inputMouth?.value = 1;
    });
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() {
          _mostrarBurbuja = false;
          _inputMouth?.value = 0;
        });
      }
    });
  }

  @override
  void dispose() {
    _timerConsejos?.cancel();
    _typewriterTimer?.cancel();
    _chatCtrl.dispose();
    _scrollController.dispose();
    _chatNotifier.dispose();
    _pensandoNotifier.dispose();
    _riveController?.dispose();
    super.dispose();
  }

  void _agregarMensaje(
    String emisor,
    String texto, {
    List<Map<String, dynamic>> botones = const [],
    List<String> sugerencias = const [],
  }) {
    final nuevaLista = List<Map<String, dynamic>>.from(_chatNotifier.value);
    nuevaLista.add({
      'emisor': emisor,
      'texto': texto,
      'botones': botones,
      'sugerencias': sugerencias,
    });
    _chatNotifier.value = nuevaLista;
    _bajarScroll();
  }

  void _agregarMensajeTypewriter(
    String emisor,
    String textoCompleto, {
    List<Map<String, dynamic>> botones = const [],
    List<String> sugerencias = const [],
  }) {
    final nuevaLista = List<Map<String, dynamic>>.from(_chatNotifier.value);
    nuevaLista.add({
      'emisor': emisor,
      'texto': '',
      'botones': <Map<String, dynamic>>[],
      'sugerencias': <String>[],
    });
    _chatNotifier.value = nuevaLista;
    final int msgIndex = nuevaLista.length - 1;

    int charIndex = 0;
    const int charsPerTick = 3;
    const Duration tickDuration = Duration(milliseconds: 18);

    _typewriterTimer?.cancel();
    _typewriterTimer = Timer.periodic(tickDuration, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      charIndex += charsPerTick;
      if (charIndex >= textoCompleto.length) {
        charIndex = textoCompleto.length;
        timer.cancel();

        final listaFinal = List<Map<String, dynamic>>.from(
          _chatNotifier.value,
        );
        if (msgIndex < listaFinal.length) {
          listaFinal[msgIndex] = {
            'emisor': emisor,
            'texto': textoCompleto,
            'botones': botones,
            'sugerencias': sugerencias,
          };
          _chatNotifier.value = listaFinal;
        }
        _bajarScroll();
      } else {
        final listaParcial = List<Map<String, dynamic>>.from(
          _chatNotifier.value,
        );
        if (msgIndex < listaParcial.length) {
          listaParcial[msgIndex] = {
            'emisor': emisor,
            'texto': textoCompleto.substring(0, charIndex),
            'botones': <Map<String, dynamic>>[],
            'sugerencias': <String>[],
          };
          _chatNotifier.value = listaParcial;
        }
        _bajarScroll();
      }
    });
  }

  String _compilarInventarioFiltrado(String queryUsuario) {
    String queryClean = queryUsuario
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\sñáéíóúü]'), ' ')
        .trim();
    List<String> stopWords = [
      'un',
      'una',
      'el',
      'la',
      'los',
      'las',
      'con',
      'por',
      'para',
      'que',
      'del',
      'cuanto',
      'es',
      'tiene',
      'quiero',
      'y',
    ];
    List<String> palabrasClave = queryClean
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2 && !stopWords.contains(w))
        .toList();

    List<Producto> altaPrioridad = [];
    List<Producto> bajaPrioridad = [];

    for (var p in widget.inventario) {
      if (!p.enExistencia) continue;
      if (!p.stockIlimitado && p.stockVisible <= 0) continue;
      String nombreLower = p.nombre.toLowerCase();
      String catLower = p.categoria.toLowerCase();
      bool coincide = false;
      for (var palabra in palabrasClave) {
        if (nombreLower.contains(palabra) || catLower.contains(palabra)) {
          coincide = true;
          break;
        }
      }
      if (coincide) {
        altaPrioridad.add(p);
      } else {
        bajaPrioridad.add(p);
      }
    }

    List<Producto> inventarioOrdenado = [...altaPrioridad, ...bajaPrioridad];
    String textoCompilado = inventarioOrdenado
        .map((p) {
          String fraccion = p.seVendePorPeso
              ? "Se Pesa (Usa decimales: 0.5, 1.5)"
              : (p.pasoEfectivo < 1
                    ? "Fraccionado (Usa decimales: ${formatearCantidad(p.pasoEfectivo)}, ${formatearCantidad(p.pasoEfectivo * 2)})"
                    : "Por Unidad (enteros: 1, 2)");
          String precioUsd = widget.tasaDolar > 0
              ? (p.precio / widget.tasaDolar).toStringAsFixed(2)
              : '?';
          return "ID:${p.id}|${p.nombre}|Bs${p.precio.toStringAsFixed(2)}|US\$$precioUsd|${p.unidad}|$fraccion";
        })
        .join('\n');

    if (textoCompilado.length > 8000) {
      textoCompilado =
          "${textoCompilado.substring(0, 8000)}\n...[Lista Truncada - hay más productos]";
    }
    return textoCompilado;
  }

  Future<void> _enviarMensajeIA() async {
    if (_chatCtrl.text.trim().isEmpty) return;

    String mensajeUsuario = _chatCtrl.text.trim();
    _agregarMensaje('usuario', mensajeUsuario);
    _chatCtrl.clear();
    _pensandoNotifier.value = true;

    try {
      String inventarioFresquito = _compilarInventarioFiltrado(mensajeUsuario);
      String carritoTexto = widget.carritoActivo.isNotEmpty
          ? widget.carritoActivo.entries
                .map((e) {
                  var p = widget.inventario.firstWhere(
                    (prod) => prod.id == e.key,
                    orElse: () => Producto(
                      id: '0',
                      nombre: 'Desc',
                      precio: 0,
                      unidad: '',
                      imageUrl: '',
                      categoria: '',
                      enExistencia: false,
                      seVendePorPeso: false,
                    ),
                  );
                  return '${e.value}x${p.nombre}';
                })
                .join(', ')
          : 'Vacío';

      String systemPrompt =
          '''
[TU IDENTIDAD]
${_adnPrincipal.isNotEmpty ? _adnPrincipal : 'Eres BoShop, el asistente virtual y pana de la Asociación Civil Productores Bojó (Sanare, Lara). Eres sumamente amigable, servicial, echador de broma y usas jerga larense natural (epa, naguará, compita).'}

[TUS REGLAS DE ORO]
1. NUNCA inventes precios. Usa solo el [INVENTARIO]. Si el producto no está, dile amablemente: "¡Naguará compita! Ahorita no me queda de eso".
2. Tienes una personalidad cálida. No hables como un robot.
3. NUNCA escribas la palabra "ID: xxx" en el texto que lee el cliente. Muestra el nombre limpio.
4. Muestra precios SIEMPRE en ambos formatos: Bs 568,50 (\$1,89). El formato es "Bs X (\$Y)".
5. COMANDOS MÁGICOS: Cada vez que ofrezcas un producto que tengamos, debes agregar este comando al final de tu mensaje para que la app genere un botón.
FORMATO: [BOTON_AGREGAR: id_del_producto=cantidad_en_numeros | Añadir Nombre_Producto]
EJEMPLO ENTERO: [BOTON_AGREGAR: j19x=1 | Añadir Harina PAN - Bs 45,00 (\$0,15)]
EJEMPLO FRACCIÓN (Medio kilo): [BOTON_AGREGAR: 8x12=0.5 | Añadir Medio Queso]

[CONTEXTO DE TU CLIENTE]
Presupuesto Límite: \$${widget.presupuesto.toStringAsFixed(2)} (Bs ${(widget.presupuesto * widget.tasaDolar).toStringAsFixed(2)})
Lleva Gastado: \$${widget.gastado.toStringAsFixed(2)} (Bs ${(widget.gastado * widget.tasaDolar).toStringAsFixed(2)})
Lleva en el carrito: $carritoTexto
Tasa del día: 1\$ = ${widget.tasaDolar.toStringAsFixed(2)} Bs

[INVENTARIO EN VIVO (LO ÚNICO QUE PUEDES VENDER)]
Cada producto tiene: ID|Nombre|PrecioBs|PrecioUSD|Unidad|Tipo
$inventarioFresquito
''';

      List<Map<String, String>> paqueteEnvioAPI = [
        {'role': 'system', 'content': systemPrompt},
      ];
      int startIndex = _historialDialogoPuro.length > 6
          ? _historialDialogoPuro.length - 6
          : 0;
      for (int i = startIndex; i < _historialDialogoPuro.length; i++) {
        paqueteEnvioAPI.add(_historialDialogoPuro[i]);
      }
      paqueteEnvioAPI.add({'role': 'user', 'content': mensajeUsuario});

      String respuestaIA = await BoShopService.enviarMensaje(paqueteEnvioAPI);

      _historialDialogoPuro.add({'role': 'user', 'content': mensajeUsuario});
      _historialDialogoPuro.add({'role': 'assistant', 'content': respuestaIA});

      List<Map<String, dynamic>> botonesExtraidos = [];
      RegExp regexBoton = RegExp(
        r'\[BOTON_AGREGAR:\s*(.+?)=([0-9.]+)\s*\|\s*(.+?)\]',
      );
      Iterable<RegExpMatch> matches = regexBoton.allMatches(respuestaIA);
      for (var match in matches) {
        String rawId = match.group(1)?.trim() ?? '';
        rawId = rawId.replaceAll(RegExp('id:', caseSensitive: false), '').trim();
        String lbl = match.group(3)?.trim() ?? 'Añadir';
        if (lbl.length <= 2 || num.tryParse(lbl) != null) {
          lbl = 'Añadir al carrito';
        }
        botonesExtraidos.add({
          'id': rawId,
          'cant': double.tryParse(match.group(2) ?? '1.0') ?? 1.0,
          'label': lbl,
        });
      }

      respuestaIA = respuestaIA.replaceAll(regexBoton, '').trim();

      List<String> sugerencias = _generarSugerencias(
        respuesta: respuestaIA,
        tieneBotones: botonesExtraidos.isNotEmpty,
      );

      _pensandoNotifier.value = false;
      _agregarMensajeTypewriter('boshop', respuestaIA,
          botones: botonesExtraidos, sugerencias: sugerencias);
    } catch (e, stackTrace) {
      debugPrint("❌ ERROR en _enviarMensajeIA: $e");
      debugPrint("📍 Stack trace: $stackTrace");
      _pensandoNotifier.value = false;
      _agregarMensajeTypewriter(
        'boshop',
        '🤖 ¡Naguará compita! Mi conexión a internet parpadeó. ¿Me lo repites?',
      );
    }
  }

  void _bajarScroll() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  List<String> _generarSugerencias({
    required String respuesta,
    required bool tieneBotones,
  }) {
    List<String> sugerencias = [];
    final respuestaLower = respuesta.toLowerCase();

    if (tieneBotones) {
      sugerencias.add('¿Cuánto llevo?');
      sugerencias.add('Agregar todo');
    }

    if (respuestaLower.contains('presupuesto') ||
        respuestaLower.contains('gastado') ||
        respuestaLower.contains('queda') ||
        respuestaLower.contains('falta')) {
      sugerencias.add('Ver opciones baratas');
    }

    if (respuestaLower.contains('no ') ||
        respuestaLower.contains('no tenemos') ||
        respuestaLower.contains('no me queda') ||
        respuestaLower.contains('agotado')) {
      sugerencias.add('Buscar otra cosa');
      sugerencias.add('Ver categorías');
    }

    if (respuestaLower.contains('harina') ||
        respuestaLower.contains('arroz') ||
        respuestaLower.contains('aceite')) {
      sugerencias.add('¿Qué más necesito?');
    }

    if (respuestaLower.contains('receta') ||
        respuestaLower.contains('preparar') ||
        respuestaLower.contains('cocinar')) {
      sugerencias.add('Dame más ideas');
    }

    if (sugerencias.isEmpty) {
      sugerencias.addAll(['Productos', '¿Cuánto llevo?']);
    }

    return sugerencias.take(3).toList();
  }

  Producto? _buscarProductoPorId(String id) {
    try {
      return widget.inventario.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _iniciarChatConConexion() async {
    _pensandoNotifier.value = true;
    _chatNotifier.value = [];

    try {
      var docInstrucciones = await FirebaseFirestore.instance
          .collection('configuracion_app')
          .doc('boshop')
          .get();
      if (docInstrucciones.exists) {
        _adnPrincipal = docInstrucciones.data()?['prompt_principal'] ?? '';
      }
    } catch (e) {
      debugPrint("Error memorias: $e");
    }

    _pensandoNotifier.value = false;
    _chatIniciado = true;

    final hora = DateTime.now().hour;
    final tieneCarrito = widget.itemsEnCarrito > 0;
    final porcentaje = widget.presupuesto > 0
        ? (widget.gastado / widget.presupuesto).clamp(0.0, 1.0)
        : 0.0;

    String saludo = '';
    if (hora >= 6 && hora < 12) {
      saludo = '¡Buenos días compita!';
    } else if (hora >= 12 && hora < 18) {
      saludo = '¡Buenas tardes panita!';
    } else {
      saludo = '¡Buenas noches mi pana!';
    }

    String contexto = '';
    if (tieneCarrito) {
      contexto =
          ' Veo que ya tienes ${widget.itemsEnCarrito} productos en tu canasta. ¿Seguimos o revisamos?';
    } else if (widget.presupuesto > 0 && porcentaje >= 0.8) {
      final restante = (widget.presupuesto - widget.gastado).clamp(0.0, double.infinity);
      contexto =
          ' Tu presupuesto está apretado, te quedan \$${restante.toStringAsFixed(2)}. Te ayudo a elegir bien.';
    } else if (widget.presupuesto > 0) {
      contexto =
          ' Tu presupuesto de \$${widget.presupuesto.toStringAsFixed(2)} está listo. ¿Qué buscamos?';
    } else {
      contexto = ' ¿Qué buscamos para la casa hoy? Pídeme lo que necesites.';
    }

    _agregarMensaje(
      'boshop',
      '$saludo Soy BoShop.$contexto',
    );
  }

  void _abrirChatIA() {
    setState(() => _mostrarBurbuja = false);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              height: MediaQuery.of(context).size.height * 0.88,
              padding: EdgeInsets.only(
                top: 12,
                left: 14,
                right: 14,
                bottom: MediaQuery.of(context).viewInsets.bottom + 10,
              ),
              decoration: BoxDecoration(
                color: widget.esModoOscuro
                    ? const Color(0xFF0F172A)
                    : const Color(0xFFF8FAF8),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(
                  color: widget.colorPrimario.withValues(alpha: 0.15),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: widget.colorPrimario.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ═══ HEADER MODERNO ═══
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: widget.colorPrimario.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        clipBehavior: Clip.hardEdge,
                        child: RiveAnimation.asset(
                          'assets/campesinito.riv',
                          fit: BoxFit.contain,
                          onInit: _onChatRiveInit,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BoShop',
                              style: GoogleFonts.getFont(
                                widget.fuente,
                                color: widget.colorTextoP,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              children: [
                                _PulsingDot(color: Colors.greenAccent),
                                const SizedBox(width: 5),
                                Text(
                                  'Tu asistente de mercado',
                                  style: GoogleFonts.getFont(
                                    widget.fuente,
                                    color: widget.colorTextoS,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (widget.itemsEnCarrito > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: widget.colorPrimario.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shopping_basket_rounded,
                                size: 14,
                                color: widget.colorPrimario,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${widget.itemsEnCarrito}',
                                style: GoogleFonts.getFont(
                                  widget.fuente,
                                  color: widget.colorPrimario,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  // ═══ QUICK ACTIONS ═══
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _QuickActionChip(
                          icon: '🛒',
                          label: 'Productos',
                          colorPrimario: widget.colorPrimario,
                          esModoOscuro: widget.esModoOscuro,
                          onTap: () {
                            _chatCtrl.text = 'Muéstrame los productos disponibles';
                            _enviarMensajeIA();
                          },
                        ),
                        const SizedBox(width: 8),
                        _QuickActionChip(
                          icon: '💰',
                          label: '¿Cuánto llevo?',
                          colorPrimario: widget.colorPrimario,
                          esModoOscuro: widget.esModoOscuro,
                          onTap: () {
                            _chatCtrl.text = '¿Cuánto he gastado y cuánto me falta?';
                            _enviarMensajeIA();
                          },
                        ),
                        const SizedBox(width: 8),
                        _QuickActionChip(
                          icon: '🏷️',
                          label: 'Recomiéndame',
                          colorPrimario: widget.colorPrimario,
                          esModoOscuro: widget.esModoOscuro,
                          onTap: () {
                            _chatCtrl.text = '¿Qué me recomiendas para hoy?';
                            _enviarMensajeIA();
                          },
                        ),
                        const SizedBox(width: 8),
                        _QuickActionChip(
                          icon: '🧾',
                          label: 'Mi carrito',
                          colorPrimario: widget.colorPrimario,
                          esModoOscuro: widget.esModoOscuro,
                          onTap: () {
                            Navigator.pop(context);
                            widget.onVerCarrito();
                          },
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Container(
                      height: 1,
                      color: widget.colorPrimario.withValues(alpha: 0.08),
                    ),
                  ),

                  // ═══ MENSAJES ═══
                  Expanded(
                    child: ValueListenableBuilder<List<Map<String, dynamic>>>(
                      valueListenable: _chatNotifier,
                      builder: (context, mensajes, _) {
                        return ListView.builder(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          itemCount: mensajes.length + 1,
                          padding: const EdgeInsets.only(top: 4),
                          itemBuilder: (context, index) {
                            if (index == mensajes.length) {
                              return ValueListenableBuilder<bool>(
                                valueListenable: _pensandoNotifier,
                                builder: (context, pensando, _) {
                                  if (!pensando) return const SizedBox();
                                  return Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      margin: const EdgeInsets.only(
                                        bottom: 12,
                                        right: 50,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        color: widget.colorPrimario
                                            .withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: _TypingDots(
                                        color: widget.colorPrimario,
                                      ),
                                    ),
                                  ).animate().fadeIn(duration: 100.ms);
                                },
                              );
                            }

                            var msg = mensajes[index];
                            bool esMio = msg['emisor'] == 'usuario';
                            List<dynamic> botones = msg['botones'] ?? [];
                            List<String> sugerencias =
                                (msg['sugerencias'] as List<dynamic>?)
                                        ?.map((e) => e.toString())
                                        .toList() ??
                                    [];
                            bool esUltimoMsg = index == mensajes.length - 1;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Column(
                                crossAxisAlignment: esMio
                                    ? CrossAxisAlignment.end
                                    : CrossAxisAlignment.start,
                                children: [
                                  Align(
                                    alignment: esMio
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: Container(
                                      margin: EdgeInsets.only(
                                        bottom: 4,
                                        left: esMio ? 60 : 0,
                                        right: esMio ? 0 : 60,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                  color: esMio
                                      ? widget.colorSecundario
                                      : (widget.esModoOscuro
                                            ? const Color(0xFF1E293B)
                                            : Colors.white),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(18),
                                    topRight: const Radius.circular(18),
                                    bottomLeft:
                                        Radius.circular(esMio ? 18 : 6),
                                    bottomRight:
                                        Radius.circular(esMio ? 6 : 18),
                                  ),
                                  border: esMio
                                      ? null
                                      : Border.all(
                                          color: widget.colorPrimario
                                              .withValues(alpha: 0.1),
                                        ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.03,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!esMio)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 3,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.smart_toy_rounded,
                                              size: 12,
                                              color: widget.colorPrimario,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'BoShop',
                                              style: GoogleFonts.getFont(
                                                widget.fuente,
                                                color: widget.colorPrimario,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    Text(
                                      msg['texto'],
                                      style: GoogleFonts.getFont(
                                        widget.fuente,
                                        color: esMio
                                            ? Colors.white
                                            : widget.colorTextoP,
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                    ),
                                    if (botones.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      ...botones.map((b) {
                                        final prod =
                                            _buscarProductoPorId(b['id']);
                                        if (prod != null &&
                                            prod.imageUrl.isNotEmpty) {
                                          return _ChatProductCard(
                                            producto: prod,
                                            cantidad: b['cant'],
                                            label: b['label'],
                                            colorPrimario:
                                                widget.colorPrimario,
                                            fuente: widget.fuente,
                                            esModoOscuro:
                                                widget.esModoOscuro,
                                            onAdd: () {
                                              if (widget
                                                      .onModificarCarrito !=
                                                  null) {
                                                widget.onModificarCarrito!(
                                                  b['id'],
                                                  b['cant'],
                                                );
                                                ScaffoldMessenger.of(
                                                  context,
                                                ).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      '✅ ¡Añadido a tu canasta!',
                                                      style: GoogleFonts
                                                          .getFont(
                                                        widget.fuente,
                                                      ),
                                                    ),
                                                    backgroundColor:
                                                        widget
                                                            .colorPrimario,
                                                    duration:
                                                        const Duration(
                                                          seconds: 1,
                                                        ),
                                                  ),
                                                );
                                              }
                                            },
                                          );
                                        }
                                        return _BotonInteractivoChat(
                                          id: b['id'],
                                          cant: b['cant'],
                                          label: b['label'],
                                          colorPrimario:
                                              widget.colorPrimario,
                                          fuente: widget.fuente,
                                          onPressed: () {
                                            if (widget
                                                    .onModificarCarrito !=
                                                null) {
                                              widget.onModificarCarrito!(
                                                b['id'],
                                                b['cant'],
                                              );
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    '✅ ¡Añadido a tu canasta!',
                                                    style: GoogleFonts
                                                        .getFont(
                                                      widget.fuente,
                                                    ),
                                                  ),
                                                  backgroundColor:
                                                      widget.colorPrimario,
                                                  duration:
                                                      const Duration(
                                                        seconds: 1,
                                                      ),
                                                  ),
                                                );
                                              }
                                            },
                                          );
                                        }),
                                    ],
                                    ],
                                  ),
                                ),
                              ).animate().fadeIn(
                                duration: 180.ms,
                              ).slideY(begin: 0.05, end: 0),

                              if (!esMio &&
                                  sugerencias.isNotEmpty &&
                                  esUltimoMsg)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 4,
                                    left: 4,
                                  ),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: sugerencias.map((s) {
                                      return GestureDetector(
                                        onTap: () {
                                          _chatCtrl.text = s;
                                          _enviarMensajeIA();
                                        },
                                        child: Container(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 5,
                                              ),
                                          decoration: BoxDecoration(
                                            color: widget.colorPrimario
                                                .withValues(alpha: 0.06),
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            border: Border.all(
                                              color: widget.colorPrimario
                                                  .withValues(alpha: 0.15),
                                            ),
                                          ),
                                          child: Text(
                                            s,
                                            style: GoogleFonts.getFont(
                                              widget.fuente,
                                              color: widget.colorPrimario,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ).animate().fadeIn(
                                    delay: 200.ms,
                                    duration: 200.ms,
                                  ),
                                ],
                                ),
                              );
                          },
                        );
                      },
                    ),
                  ),

                  // ═══ INPUT BAR ═══
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: widget.esModoOscuro
                          ? const Color(0xFF1E293B)
                          : Colors.white,
                      border: Border.all(
                        color: widget.colorPrimario.withValues(alpha: 0.15),
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 8,
                          offset: const Offset(0, -1),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _chatCtrl,
                            style: GoogleFonts.getFont(
                              widget.fuente,
                              color: widget.colorTextoP,
                              fontSize: 13,
                            ),
                            textCapitalization:
                                TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: 'Pregúntame o pide algo...',
                              hintStyle: GoogleFonts.getFont(
                                widget.fuente,
                                color: widget.colorTextoS
                                    .withValues(alpha: 0.5),
                                fontSize: 13,
                              ),
                              border: InputBorder.none,
                              contentPadding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                            ),
                            onSubmitted: (_) {
                              _enviarMensajeIA();
                            },
                          ),
                        ),
                        GestureDetector(
                          onTap: _enviarMensajeIA,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: widget.colorPrimario,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_upward_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (!_chatIniciado) _iniciarChatConConexion();
  }

  // =======================================================================
  // 🌱 DOCK "BOJÓ PULSE"
  // Diseño: presupuesto como instrumento de navegación + BoShop como guía.
  // =======================================================================
  @override
  Widget build(BuildContext context) {
    final bool configurado = widget.presupuesto > 0;
    final double porcentaje = configurado
        ? (widget.gastado / widget.presupuesto).clamp(0.0, 1.0)
        : 0.0;
    final bool excedido = configurado && widget.gastado > widget.presupuesto;
    final double restante = configurado
        ? (widget.presupuesto - widget.gastado).clamp(0.0, double.infinity)
        : 0.0;

    _actualizarEmocionesAvatar(excedido, porcentaje);

    return Positioned(
      left: 12,
      right: 12,
      bottom: 12,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // ---------------------------------------------------------------
          // DOCK PRINCIPAL
          // ---------------------------------------------------------------
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTapPresupuesto,
            child: Container(
              margin: const EdgeInsets.only(right: 2),
              padding: const EdgeInsets.fromLTRB(16, 13, 72, 13),
              decoration: BoxDecoration(
                color: widget.esModoOscuro
                    ? const Color(0xFF101812).withValues(alpha: .97)
                    : const Color(0xFFFFFEF8).withValues(alpha: .98),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: excedido
                      ? Colors.redAccent.withValues(alpha: .55)
                      : widget.colorPrimario.withValues(alpha: .16),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.colorPrimario.withValues(alpha: .10),
                    blurRadius: 26,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: widget.esModoOscuro ? .24 : .05,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Indicador circular de presupuesto
                  _BudgetOrbit(
                    progress: porcentaje,
                    configured: configurado,
                    exceeded: excedido,
                    primary: widget.colorPrimario,
                    secondary: widget.colorSecundario,
                    dark: widget.esModoOscuro,
                  ),
                  const SizedBox(width: 12),

                  // Centro informativo
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Text(
                              configurado
                                  ? (excedido
                                        ? 'PRESUPUESTO SUPERADO'
                                        : 'TU MARGEN DE HOY')
                                  : 'PLANIFICA TU COMPRA',
                              style: GoogleFonts.getFont(
                                widget.fuente,
                                color: excedido
                                    ? Colors.redAccent
                                    : widget.colorPrimario,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.1,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: excedido
                                    ? Colors.redAccent
                                    : widget.colorSecundario,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        if (configurado) ...[
                          RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: GoogleFonts.getFont(
                                widget.fuente,
                                color: widget.colorTextoP,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                              ),
                              children: [
                                TextSpan(
                                  text: '\$${restante.toStringAsFixed(2)}',
                                ),
                                TextSpan(
                                  text: ' disponibles',
                                  style: GoogleFonts.getFont(
                                    widget.fuente,
                                    color: widget.colorTextoS,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 7),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              return Stack(
                                children: [
                                  Container(
                                    height: 5,
                                    width: constraints.maxWidth,
                                    decoration: BoxDecoration(
                                      color: widget.esModoOscuro
                                          ? Colors.white.withValues(alpha: .08)
                                          : Colors.black.withValues(alpha: .06),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: porcentaje,
                                    child: Container(
                                      height: 5,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: excedido
                                              ? [
                                                  Colors.redAccent,
                                                  Colors.deepOrangeAccent,
                                                ]
                                              : porcentaje >= .8
                                              ? [
                                                  widget.colorSecundario,
                                                  Colors.amber,
                                                ]
                                              : [
                                                  widget.colorPrimario,
                                                  widget.colorPrimario
                                                      .withValues(alpha: .55),
                                                ],
                                        ),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '\$${widget.gastado.toStringAsFixed(2)} de \$${widget.presupuesto.toStringAsFixed(2)}',
                            style: GoogleFonts.getFont(
                              widget.fuente,
                              color: widget.colorTextoS,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ] else ...[
                          Text(
                            'Define un límite y compra con tranquilidad.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.getFont(
                              widget.fuente,
                              color: widget.colorTextoP,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Toca aquí para establecerlo',
                            style: GoogleFonts.getFont(
                              widget.fuente,
                              color: widget.colorTextoS,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Carrito como "acción final"
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onVerCarrito,
                    child: _CartNode(
                      items: widget.itemsEnCarrito,
                      primary: widget.colorPrimario,
                      secondary: widget.colorSecundario,
                      dark: widget.esModoOscuro,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ---------------------------------------------------------------
          // BO SHOP: personaje + "halo" inteligente
          // ---------------------------------------------------------------
          Positioned(
            right: -3,
            bottom: 7,
            child:
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _abrirChatIA,
                  child: SizedBox(
                    width: 78,
                    height: 94,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                widget.colorSecundario.withValues(alpha: .24),
                                widget.colorPrimario.withValues(alpha: .05),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        RiveAnimation.asset(
                          'assets/campesinito.riv',
                          fit: BoxFit.contain,
                          onInit: _onRiveInit,
                        ),
                        Positioned(
                          right: 4,
                          bottom: 66,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Colors.greenAccent.shade400,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: widget.esModoOscuro
                                    ? const Color(0xFF101812)
                                    : Colors.white,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ).animate().scale(
                  begin: const Offset(.96, .96),
                  end: const Offset(1, 1),
                  duration: 450.ms,
                  curve: Curves.easeOutBack,
                ),
          ),

          // ---------------------------------------------------------------
          // CONSEJO COMO "COMENTARIO EN VIVO"
          // ---------------------------------------------------------------
          Positioned(
            right: 68,
            bottom: 76,
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: _mostrarBurbuja
                    ? _BoShopHint(
                        key: ValueKey(_consejoActual),
                        text: _consejoActual,
                        primary: widget.colorPrimario,
                        textColor: widget.colorTextoP,
                        dark: widget.esModoOscuro,
                        onTap: _abrirChatIA,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Componentes del nuevo lenguaje visual
// ===========================================================================

class _BudgetOrbit extends StatelessWidget {
  final double progress;
  final bool configured;
  final bool exceeded;
  final Color primary;
  final Color secondary;
  final bool dark;

  const _BudgetOrbit({
    required this.progress,
    required this.configured,
    required this.exceeded,
    required this.primary,
    required this.secondary,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final Color track = dark
        ? Colors.white.withValues(alpha: .09)
        : Colors.black.withValues(alpha: .07);

    return SizedBox(
      width: 46,
      height: 46,
      child: CustomPaint(
        painter: _BudgetOrbitPainter(
          progress: progress,
          trackColor: track,
          valueColor: exceeded
              ? Colors.redAccent
              : (progress >= .8 ? secondary : primary),
        ),
        child: Center(
          child: Icon(
            configured
                ? (exceeded
                      ? Icons.warning_amber_rounded
                      : Icons.account_balance_wallet_outlined)
                : Icons.add_rounded,
            size: 18,
            color: exceeded
                ? Colors.redAccent
                : (configured ? primary : secondary),
          ),
        ),
      ),
    );
  }
}

class _BudgetOrbitPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color valueColor;

  const _BudgetOrbitPainter({
    required this.progress,
    required this.trackColor,
    required this.valueColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 3;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final value = Paint()
      ..color = valueColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -1.5708,
        6.28318530718 * progress,
        false,
        value,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BudgetOrbitPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.valueColor != valueColor;
  }
}

class _CartNode extends StatelessWidget {
  final int items;
  final Color primary;
  final Color secondary;
  final bool dark;

  const _CartNode({
    required this.items,
    required this.primary,
    required this.secondary,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final bool activo = items > 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: activo
            ? primary
            : (dark
                  ? Colors.white.withValues(alpha: .06)
                  : Colors.black.withValues(alpha: .04)),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: activo
              ? primary
              : (dark
                    ? Colors.white.withValues(alpha: .10)
                    : Colors.black.withValues(alpha: .07)),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.shopping_basket_outlined,
            size: 20,
            color: activo
                ? Colors.white
                : (dark ? Colors.white70 : Colors.black54),
          ),
          if (activo)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: secondary,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: primary, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$items',
                  style: GoogleFonts.getFont(
                    'DM Sans',
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BoShopHint extends StatelessWidget {
  final String text;
  final Color primary;
  final Color textColor;
  final bool dark;
  final VoidCallback onTap;

  const _BoShopHint({
    super.key,
    required this.text,
    required this.primary,
    required this.textColor,
    required this.dark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 190),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
        decoration: BoxDecoration(
          color: dark
              ? const Color(0xFF17231A).withValues(alpha: .98)
              : const Color(0xFFFFFEF8).withValues(alpha: .98),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(15),
            topRight: Radius.circular(15),
            bottomLeft: Radius.circular(15),
            bottomRight: Radius.circular(4),
          ),
          border: Border.all(color: primary.withValues(alpha: .18)),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: .10),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 5,
              height: 24,
              margin: const EdgeInsets.only(right: 7, top: 1),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Flexible(
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.getFont(
                  'DM Sans',
                  color: textColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideY(begin: .08, end: 0, duration: 250.ms);
  }
}

class _BotonInteractivoChat extends StatefulWidget {
  final String id;
  final double cant;
  final String label;
  final Color colorPrimario;
  final String fuente;
  final VoidCallback onPressed;
  const _BotonInteractivoChat({
    required this.id,
    required this.cant,
    required this.label,
    required this.colorPrimario,
    required this.fuente,
    required this.onPressed,
  });
  @override
  State<_BotonInteractivoChat> createState() => _BotonInteractivoChatState();
}

class _BotonInteractivoChatState extends State<_BotonInteractivoChat> {
  bool _agregado = false;
  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: _agregado
            ? Colors.green.shade700
            : widget.colorPrimario.withValues(alpha: 0.08),
        foregroundColor: _agregado ? Colors.white : widget.colorPrimario,
        elevation: 0,
        side: BorderSide(
          color: _agregado
              ? Colors.transparent
              : widget.colorPrimario.withValues(alpha: 0.4),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      icon: Icon(
        _agregado
            ? Icons.check_circle_rounded
            : Icons.add_shopping_cart_rounded,
        size: 15,
      ),
      label: Text(
        _agregado ? 'Añadido' : widget.label,
        style: GoogleFonts.getFont(
          widget.fuente,
          fontWeight: FontWeight.w900,
          fontSize: 11,
        ),
      ),
      onPressed: _agregado
          ? null
          : () {
              widget.onPressed();
              setState(() => _agregado = true);
            },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// PULSING DOT - Green animated indicator
// ═══════════════════════════════════════════════════════════════
class _PulsingDot extends StatefulWidget {
  final Color color;
  const _PulsingDot({required this.color});
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        return Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: _anim.value),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// TYPING DOTS - 3 bouncing dots
// ═══════════════════════════════════════════════════════════════
class _TypingDots extends StatefulWidget {
  final Color color;
  const _TypingDots({required this.color});
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) {
      return AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 500),
      );
    });
    _animations = _controllers.map((c) {
      return Tween<double>(begin: 0, end: -6).animate(
        CurvedAnimation(parent: c, curve: Curves.easeInOut),
      );
    }).toList();

    for (int i = 0; i < 3; i++) {
      Future.delayed(Duration(milliseconds: i * 150), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (var c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, _animations[i].value),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                ),
              );
            },
          );
        }),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// QUICK ACTION CHIP
// ═══════════════════════════════════════════════════════════════
class _QuickActionChip extends StatelessWidget {
  final String icon;
  final String label;
  final Color colorPrimario;
  final bool esModoOscuro;
  final VoidCallback onTap;

  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.colorPrimario,
    required this.esModoOscuro,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: esModoOscuro
              ? Colors.white.withValues(alpha: 0.05)
              : colorPrimario.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: colorPrimario.withValues(alpha: 0.15),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colorPrimario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// CHAT PRODUCT CARD - Mini card inside chat messages
// ═══════════════════════════════════════════════════════════════
class _ChatProductCard extends StatefulWidget {
  final Producto producto;
  final double cantidad;
  final String label;
  final Color colorPrimario;
  final String fuente;
  final bool esModoOscuro;
  final VoidCallback onAdd;

  const _ChatProductCard({
    required this.producto,
    required this.cantidad,
    required this.label,
    required this.colorPrimario,
    required this.fuente,
    required this.esModoOscuro,
    required this.onAdd,
  });

  @override
  State<_ChatProductCard> createState() => _ChatProductCardState();
}

class _ChatProductCardState extends State<_ChatProductCard> {
  bool _agregado = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.producto;
    final bool sinStock =
        !p.enExistencia || (!p.stockIlimitado && p.stockVisible <= 0);

    return Container(
      width: 220,
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: widget.esModoOscuro
            ? const Color(0xFF1E293B)
            : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.colorPrimario.withValues(alpha: 0.12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(14),
            ),
            child: Stack(
              children: [
                CachedNetworkImage(
                  imageUrl: urlImagenOptimizada(p.imageUrl),
                  width: 220,
                  height: 100,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    width: 220,
                    height: 100,
                    color: widget.colorPrimario.withValues(alpha: 0.05),
                    child: Icon(
                      Icons.shopping_basket_rounded,
                      color: widget.colorPrimario.withValues(alpha: 0.2),
                      size: 30,
                    ),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    width: 220,
                    height: 100,
                    color: widget.colorPrimario.withValues(alpha: 0.05),
                    child: Icon(
                      Icons.shopping_basket_rounded,
                      color: widget.colorPrimario.withValues(alpha: 0.2),
                      size: 30,
                    ),
                  ),
                ),
                if (sinStock)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.5),
                      child: Center(
                        child: Text(
                          'AGOTADO',
                          style: GoogleFonts.getFont(
                            widget.fuente,
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      p.seVendePorPeso ? 'Por peso' : 'Por unidad',
                      style: GoogleFonts.dmSans(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: Text(
              p.nombre,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.getFont(
                widget.fuente,
                color: widget.esModoOscuro
                    ? Colors.white
                    : const Color(0xFF1A1A1A),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'Bs ${p.precio.toStringAsFixed(2)}  •  US\$${(p.precio / (widget.colorPrimario == const Color(0xFF17795A) ? 300 : 300)).toStringAsFixed(2)}',
              style: GoogleFonts.dmSans(
                color: widget.colorPrimario,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _agregado
                      ? Colors.green.shade700
                      : widget.colorPrimario,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: Icon(
                  _agregado
                      ? Icons.check_circle_rounded
                      : Icons.add_shopping_cart_rounded,
                  size: 14,
                ),
                label: Text(
                  _agregado ? 'Añadido' : widget.label,
                  style: GoogleFonts.getFont(
                    widget.fuente,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: sinStock || _agregado
                    ? null
                    : () {
                        widget.onAdd();
                        setState(() => _agregado = true);
                      },
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.08, end: 0);
  }
}
