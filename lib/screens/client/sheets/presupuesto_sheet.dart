import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../widgets/catalogo/budget_currency_card.dart';

Color _widgetColorMuted(bool dark) =>
    dark ? Colors.white54 : const Color(0xFF727970);

Future<void> mostrarPresupuestoSheet({
  required BuildContext context,
  required bool esModoOscuro,
  required Color colorPrimario,
  required Color colorSecundario,
  required double presupuestoActual,
  required double tasaDolar,
  required void Function(double nuevoPresupuesto) onPresupuestoChanged,
}) async {
  final ctrl = TextEditingController();
  bool isDolar = true;
  double equivalente = 0.0;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 10,
            right: 10,
            bottom: MediaQuery.of(context).viewInsets.bottom + 10,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final keyboardOpen =
                  MediaQuery.of(context).viewInsets.bottom > 0;

              return Container(
                constraints: BoxConstraints(
                  maxWidth: 520,
                  maxHeight:
                      MediaQuery.of(context).size.height *
                      (keyboardOpen ? 0.72 : 0.62),
                ),
                decoration: BoxDecoration(
                  color: esModoOscuro
                      ? const Color(0xFF111A14)
                      : const Color(0xFFFFFEF9),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: colorSecundario.withValues(alpha: 0.16),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 12, 8),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: colorSecundario.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.account_balance_wallet_rounded,
                              color: colorSecundario,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'MI LÍMITE DE COMPRA',
                                  style: GoogleFonts.dmSans(
                                    color: colorSecundario,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  presupuestoActual > 0
                                      ? 'Ajustar presupuesto'
                                      : 'Definir presupuesto',
                                  style: GoogleFonts.dmSans(
                                    color: Colors.black87,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: (esModoOscuro
                                        ? Colors.white
                                        : Colors.black)
                                    .withValues(alpha: 0.06),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                color: Colors.black87,
                                size: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: esModoOscuro
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿Con cuánto quieres armar tu canasta?',
                              style: GoogleFonts.dmSans(
                                color: Colors.black87,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: BudgetCurrencyCard(
                                    active: isDolar,
                                    title: 'DÓLARES',
                                    subtitle: 'USD',
                                    color: colorSecundario,
                                    onTap: () {
                                      setModalState(() {
                                        isDolar = true;
                                        ctrl.clear();
                                        equivalente = 0;
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: BudgetCurrencyCard(
                                    active: !isDolar,
                                    title: 'BOLÍVARES',
                                    subtitle: 'BS',
                                    color: colorSecundario,
                                    onTap: () {
                                      setModalState(() {
                                        isDolar = false;
                                        ctrl.clear();
                                        equivalente = 0;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: colorSecundario.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MONTO DISPONIBLE',
                                    style: GoogleFonts.dmSans(
                                      color: _widgetColorMuted(esModoOscuro),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Text(
                                        isDolar ? '\$' : 'Bs.',
                                        style: GoogleFonts.dmSans(
                                          color: colorSecundario,
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: ctrl,
                                          autofocus: true,
                                          keyboardType:
                                              const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                          textInputAction: TextInputAction.done,
                                          onChanged: (value) {
                                            final num =
                                                double.tryParse(value) ?? 0;
                                            setModalState(() {
                                              equivalente = isDolar
                                                  ? num * tasaDolar
                                                  : (tasaDolar > 0
                                                        ? num / tasaDolar
                                                        : 0);
                                            });
                                          },
                                          style: GoogleFonts.dmSans(
                                            color: Colors.black87,
                                            fontSize: 32,
                                            fontWeight: FontWeight.w900,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: '0.00',
                                            hintStyle: GoogleFonts.dmSans(
                                              color: _widgetColorMuted(esModoOscuro)
                                                  .withValues(alpha: 0.30),
                                              fontSize: 30,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            border: InputBorder.none,
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (equivalente > 0) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: colorPrimario.withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.sync_alt_rounded,
                                      color: colorPrimario,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        isDolar
                                            ? 'Bs. ${equivalente.toStringAsFixed(2)}'
                                            : '\$${equivalente.toStringAsFixed(2)} USD',
                                        style: GoogleFonts.dmSans(
                                          color: colorPrimario,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      tasaDolar > 0
                                          ? 'BCV ${tasaDolar.toStringAsFixed(2)}'
                                          : 'BCV ---',
                                      style: GoogleFonts.dmSans(
                                        color: _widgetColorMuted(esModoOscuro),
                                        fontSize: 8,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                      child: Row(
                        children: [
                          if (presupuestoActual > 0) ...[
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () async {
                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setDouble('mi_bojo_presupuesto', 0);
                                onPresupuestoChanged(0);
                                if (!context.mounted) return;
                                Navigator.of(context).pop();
                              },
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: Colors.redAccent.withValues(alpha: 0.20),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () async {
                                final ingresado =
                                    double.tryParse(ctrl.text.trim());
                                if (ingresado == null || ingresado <= 0) return;

                                final double nuevoPresupuesto = isDolar
                                    ? ingresado
                                    : (tasaDolar > 0
                                          ? ingresado / tasaDolar
                                          : 0.0);

                                if (nuevoPresupuesto <= 0) return;

                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.setDouble(
                                  'mi_bojo_presupuesto',
                                  nuevoPresupuesto,
                                );
                                onPresupuestoChanged(nuevoPresupuesto);
                                if (!context.mounted) return;
                                Navigator.of(context).pop();
                              },
                              child: Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: colorPrimario,
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  presupuestoActual > 0
                                      ? 'GUARDAR CAMBIO'
                                      : 'DEFINIR MI LÍMITE',
                                  style: GoogleFonts.dmSans(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: .8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    },
  );

  ctrl.dispose();
}
