import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../../helpers/imagen_helper.dart';
import '../../models/producto.dart';

Future<Map<String, dynamic>?> seleccionarPresentacion({
  required BuildContext context,
  required Producto producto,
  String? codigoSeleccionado,
}) async {
  final opciones = producto.presentacionesDisponibles;
  if (opciones.length <= 1) return opciones.first;
  final scrollController = ScrollController();

  return showDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withValues(alpha: .58),
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: SafeArea(
        child: Center(
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFEFB),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .22),
                  blurRadius: 32,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE9F3E9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.view_carousel_rounded,
                        color: Color(0xFF2E7D32),
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Elige una presentación',
                            style: TextStyle(
                              color: Color(0xFF17322A),
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            producto.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF718078),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                SizedBox(
                  height: 176,
                  child: Listener(
                    onPointerSignal: (signal) {
                      if (signal is! PointerScrollEvent ||
                          !scrollController.hasClients) {
                        return;
                      }
                      GestureBinding.instance.pointerSignalResolver.register(
                        signal,
                        (event) {
                          if (event is! PointerScrollEvent ||
                              !scrollController.hasClients) {
                            return;
                          }
                          final position = scrollController.position;
                          final delta = event.scrollDelta.dx != 0
                              ? event.scrollDelta.dx
                              : event.scrollDelta.dy;
                          scrollController.animateTo(
                            (position.pixels + delta)
                                .clamp(
                                  position.minScrollExtent,
                                  position.maxScrollExtent,
                                )
                                .toDouble(),
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                          );
                        },
                      );
                    },
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.trackpad,
                          PointerDeviceKind.stylus,
                        },
                      ),
                      child: Scrollbar(
                        controller: scrollController,
                        thumbVisibility: true,
                        child: ListView.separated(
                          controller: scrollController,
                          scrollDirection: Axis.horizontal,
                          itemCount: opciones.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (context, index) {
                            final opcion = opciones[index];
                            final codigo = opcion['codigo']?.toString() ?? '';
                            final seleccionada =
                                codigo == codigoSeleccionado ||
                                (codigoSeleccionado == null && index == 0);
                            final url =
                                opcion['imageUrl']?.toString().trim() ?? '';

                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(17),
                                onTap: () =>
                                    Navigator.pop(dialogContext, opcion),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 124,
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: seleccionada
                                        ? const Color(0xFFF0F7EF)
                                        : const Color(0xFFF7F8F5),
                                    borderRadius: BorderRadius.circular(17),
                                    border: Border.all(
                                      color: seleccionada
                                          ? const Color(0xFF2E7D32)
                                          : const Color(0xFFE2E8E2),
                                      width: seleccionada ? 1.7 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: url.isEmpty
                                              ? const ColoredBox(
                                                  color: Color(0xFFE9F0E9),
                                                  child: Icon(
                                                    Icons.inventory_2_outlined,
                                                    color: Color(0xFF53815E),
                                                    size: 28,
                                                  ),
                                                )
                                              : CachedNetworkImage(
                                                  imageUrl: urlImagenOptimizada(url),
                                                  fit: BoxFit.cover,
                                                  placeholder: (_, _) =>
                                                      const ColoredBox(
                                                        color: Color(
                                                          0xFFE9F0E9,
                                                        ),
                                                        child: Center(
                                                          child:
                                                              CircularProgressIndicator(
                                                                strokeWidth: 2,
                                                              ),
                                                        ),
                                                      ),
                                                  errorWidget: (_, _, _) =>
                                                      const ColoredBox(
                                                        color: Color(
                                                          0xFFE9F0E9,
                                                        ),
                                                        child: Icon(
                                                          Icons
                                                              .broken_image_outlined,
                                                          color: Color(
                                                            0xFF7D8B7F,
                                                          ),
                                                          size: 26,
                                                        ),
                                                      ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        opcion['nombre']?.toString() ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFF203229),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        seleccionada
                                            ? 'SELECCIONADA'
                                            : 'TOCAR PARA ELEGIR',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: seleccionada
                                              ? const Color(0xFF2E7D32)
                                              : const Color(0xFF839087),
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: .35,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                const Center(
                  child: Text(
                    'Desliza para ver todas las opciones',
                    style: TextStyle(color: Color(0xFF87928A), fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ).whenComplete(scrollController.dispose);
}
