// lib/screens/admin/reportes_auditoria_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../helpers/imagen_helper.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';

class ReportesAuditoriaScreen extends StatefulWidget {
  const ReportesAuditoriaScreen({super.key});

  @override
  State<ReportesAuditoriaScreen> createState() =>
      _ReportesAuditoriaScreenState();
}

class _ReportesAuditoriaScreenState extends State<ReportesAuditoriaScreen> {
  final Color _bg = const Color(0xFFF2F7F2);
  final Color _colorMorado = const Color(0xFF8B5CF6);
  final Color _colorPrimario = const Color(0xFF2E7D32);
  final Color _card = Colors.white;
  final Color _textPrimary = const Color(0xFF0F172A);
  final Color _textMuted = const Color(0xFF737B74);
  final Color _border = const Color(0xFFE2E8E4);

  String _nombreAsociado = 'Compañero';

  @override
  void initState() {
    super.initState();
    _cargarDatosAsociado();
  }

  Future<void> _cargarDatosAsociado() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _nombreAsociado = prefs.getString('asociadoNombre') ?? 'Compañero';
    });
  }

  String _calcularDuracion(Timestamp? inicio, Timestamp? fin) {
    if (inicio == null || fin == null) return '--';
    final diff = fin.toDate().difference(inicio.toDate());
    if (diff.inMinutes < 1) return '${diff.inSeconds} segs';
    return '${diff.inMinutes}m ${diff.inSeconds % 60}s';
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(
            children: [
              // APP BAR
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: _textPrimary,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Text(
                      'Gestor de Reportes',
                      style: GoogleFonts.philosopher(
                        fontWeight: FontWeight.bold,
                        color: _textPrimary,
                        fontSize: 22,
                      ),
                    ),
                  ],
                ),
              ),

              // TAB BAR
              Container(
                margin: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: TabBar(
                  indicator: BoxDecoration(
                    color: _colorMorado,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: _textMuted,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelStyle: GoogleFonts.dmSans(
                    fontWeight: FontWeight.bold,
                  ),
                  tabs: const [
                    Tab(text: 'Mi Historial'),
                    Tab(text: 'Rechequeos Disp.'),
                  ],
                ),
              ),

              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('auditoria_reportes')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError)
                      return Center(
                        child: Text(
                          'Error: ${snapshot.error}',
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      );
                    if (!snapshot.hasData)
                      return Center(
                        child: CircularProgressIndicator(
                          color: _colorMorado,
                        ),
                      );

                    var todosLosReportes = snapshot.data!.docs;

                    var misReportes = todosLosReportes
                        .where(
                          (d) =>
                              (d.data() as Map)['usuario'] ==
                              _nombreAsociado,
                        )
                        .toList();
                    misReportes.sort(
                      (a, b) => ((b.data() as Map)['hora_fin'] as Timestamp)
                          .compareTo(
                            ((a.data() as Map)['hora_fin'] as Timestamp),
                          ),
                    );

                    var rechequeos = todosLosReportes.where((d) {
                      var data = d.data() as Map;
                      return data['estado'] == 'rechequeo' &&
                          data['usuario'] != _nombreAsociado;
                    }).toList();

                    return TabBarView(
                      children: [
                        _buildTabMisReportes(misReportes),
                        _buildTabRechequeos(rechequeos),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabMisReportes(List<DocumentSnapshot> misReportes) {
    int aprobados = misReportes
        .where((d) => (d.data() as Map)['estado'] == 'aprobado')
        .length;
    int revision = misReportes
        .where((d) => (d.data() as Map)['estado'] == 'pendiente_revision')
        .length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: _CajaStat(
                  'Totales',
                  misReportes.length.toString(),
                  Colors.blueAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CajaStat(
                  'Aprobados',
                  aprobados.toString(),
                  Colors.greenAccent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CajaStat('Revisión', revision.toString(), Colors.amber),
              ),
            ],
          ),
        ),

        Expanded(
          child: misReportes.isEmpty
              ? Center(
                  child: Text(
                    'Aún no has hecho inventarios.',
                    style: GoogleFonts.dmSans(color: _textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  physics: const BouncingScrollPhysics(),
                  itemCount: misReportes.length,
                  itemBuilder: (context, index) {
                    var data =
                        misReportes[index].data() as Map<String, dynamic>;
                    String estado = data['estado'] ?? 'pendiente_revision';

                    Timestamp? inicioTs = data['hora_inicio'];
                    Timestamp? finTs = data['hora_fin'];
                    String fechaStr = finTs != null
                        ? DateFormat('dd MMM, hh:mm a').format(finTs.toDate())
                        : '--';
                    String duracion = _calcularDuracion(inicioTs, finTs);

                    Color cEstado = estado == 'aprobado'
                        ? Colors.greenAccent
                        : (estado == 'rechequeo' || estado == 'con_fallas'
                              ? Colors.redAccent
                              : Colors.amber);
                    String tEstado = estado == 'aprobado'
                        ? 'Aprobado'
                        : (estado == 'rechequeo' || estado == 'con_fallas'
                              ? 'Con Diferencias'
                              : 'En Revisión');

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                data['pasillo'] ?? 'Área',
                                style: GoogleFonts.philosopher(
                                  color: _textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: cEstado.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  tEstado,
                                  style: GoogleFonts.dmSans(
                                    color: cEstado,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Items contados: ${data['total_productos']}',
                                style: GoogleFonts.dmSans(
                                  color: _textMuted,
                                  fontSize: 13,
                                ),
                              ),
                              Row(
                                children: [
                                  Icon(
                                    Icons.timer_outlined,
                                    color: _textMuted,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    duracion,
                                    style: GoogleFonts.firaCode(
                                      color: _textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Finalizado: $fechaStr',
                            style: GoogleFonts.dmSans(
                              color: _textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTabRechequeos(List<DocumentSnapshot> rechequeos) {
    if (rechequeos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.thumb_up_rounded,
              size: 80,
              color: Colors.greenAccent.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 20),
            Text(
              '¡Todo al día!',
              style: GoogleFonts.philosopher(
                color: _textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'No hay inventarios de compañeros por rechequear.',
              style: GoogleFonts.dmSans(color: _textMuted),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      physics: const BouncingScrollPhysics(),
      itemCount: rechequeos.length,
      itemBuilder: (context, index) {
        var data = rechequeos[index].data() as Map<String, dynamic>;
        String docId = rechequeos[index].id;

        Timestamp? finTs = data['hora_fin'];
        String fechaStr = finTs != null
            ? DateFormat('dd MMM, hh:mm a').format(finTs.toDate())
            : '--';

        return Container(
          margin: const EdgeInsets.only(bottom: 15),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.warning_rounded,
                    color: Colors.redAccent,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Diferencias Detectadas',
                    style: GoogleFonts.dmSans(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              Divider(color: _border, height: 25),
              Text(
                data['pasillo'] ?? 'Área',
                style: GoogleFonts.philosopher(
                  color: _textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Auditor original: ${data['usuario']}',
                style: GoogleFonts.dmSans(color: _textMuted, fontSize: 13),
              ),
              Text(
                'Fecha original: $fechaStr',
                style: GoogleFonts.dmSans(color: _textMuted, fontSize: 12),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _colorPrimario,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _iniciarPanelRechequeo(docId, data),
                  icon: const Icon(Icons.fact_check_rounded, size: 18),
                  label: Text(
                    'TOMAR RECHEQUEO BLINDADO',
                    style: GoogleFonts.dmSans(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _iniciarPanelRechequeo(String docId, Map<String, dynamic> data) {
    List<dynamic> itemsOriginales = data['items'] ?? [];
    Map<String, int> nuevosConteos = {};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          bool todosContados = nuevosConteos.length == itemsOriginales.length;

          return FractionallySizedBox(
            heightFactor: 0.95,
            child: Container(
              decoration: BoxDecoration(
                color: _bg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
                border: Border(
                  top: BorderSide(
                    color: _colorMorado.withValues(alpha: 0.3),
                    width: 2,
                  ),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 15),
                  Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(25.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Conteo Ciego: ${data['pasillo']}',
                          style: GoogleFonts.philosopher(
                            color: _textPrimary,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Por seguridad, no puedes ver cuánto contó ${data['usuario']}. Debes ingresar la cantidad real que hay en estantería.',
                          style: GoogleFonts.dmSans(
                            color: _textMuted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: itemsOriginales.length,
                      itemBuilder: (context, index) {
                        var item = itemsOriginales[index];
                        String idProd = item['id_producto'];
                        bool yaContado = nuevosConteos.containsKey(idProd);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: yaContado
                                ? _colorPrimario.withValues(alpha: 0.1)
                                : _card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: yaContado
                                  ? _colorPrimario.withValues(alpha: 0.5)
                                  : _border,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(10),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child:
                                  item['imagen'] != null &&
                                      item['imagen'].toString().isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: urlImagenOptimizada(item['imagen']),
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      width: 50,
                                      height: 50,
                                      color: _bg,
                                      child: Icon(
                                        Icons.image,
                                        color: _textMuted,
                                      ),
                                    ),
                            ),
                            title: Text(
                              item['nombre'],
                              style: GoogleFonts.dmSans(
                                color: _textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            trailing: yaContado
                                ? Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _colorPrimario,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '${nuevosConteos[idProd]}',
                                          style: GoogleFonts.firaCode(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ).animate().scale()
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.withValues(
                                        alpha: 0.2,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Tocar para contar',
                                      style: GoogleFonts.dmSans(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                            onTap: () {
                              _abrirDialogoConteoCiego(item, (
                                int cantidadIngresada,
                              ) {
                                setModalState(() {
                                  nuevosConteos[idProd] = cantidadIngresada;
                                });
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),

                  // BOTONERA INFERIOR
                  Container(
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border: Border(
                        top: BorderSide(color: _border),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: Text(
                              'CANCELAR',
                              style: TextStyle(color: _textMuted),
                            ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: todosContados
                                  ? _colorMorado
                                  : _border,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: todosContados
                                ? () async {
                                    showDialog(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (_) => const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    );

                                    List<Map<String, dynamic>> listaRechequeo =
                                        [];
                                    nuevosConteos.forEach((id, cant) {
                                      listaRechequeo.add({
                                        'id_producto': id,
                                        'cantidad': cant,
                                      });
                                    });

                                    await FirebaseFirestore.instance
                                        .collection('auditoria_reportes')
                                        .doc(docId)
                                        .update({
                                          'estado': 'rechequeo_finalizado',
                                          'usuario_rechequeo': _nombreAsociado,
                                          'fecha_rechequeo':
                                              FieldValue.serverTimestamp(),
                                          'items_rechequeados': listaRechequeo,
                                        });

                                    if (context.mounted) {
                                      Navigator.pop(context);
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '✅ Rechequeo enviado al administrador.',
                                            style: GoogleFonts.dmSans(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          backgroundColor: _colorMorado,
                                        ),
                                      );
                                    }
                                  }
                                : null,
                            icon: const Icon(Icons.send_rounded, size: 18),
                            label: Text(
                              todosContados
                                  ? 'ENVIAR RECHEQUEO'
                                  : 'FALTAN ITEMS',
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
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
  }

  void _abrirDialogoConteoCiego(Map item, Function(int) onGuardar) async {
    bool modoBulto = false;
    TextEditingController cantDirectaCtrl = TextEditingController();
    TextEditingController bultosCtrl = TextEditingController();
    TextEditingController uniPorBultoCtrl = TextEditingController();
    TextEditingController sueltasCtrl = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          void calcularTotalBultos() {
            int bultos = int.tryParse(bultosCtrl.text) ?? 0;
            int uni = int.tryParse(uniPorBultoCtrl.text) ?? 0;
            int sueltas = int.tryParse(sueltasCtrl.text) ?? 0;
            int total = (bultos * uni) + sueltas;
            cantDirectaCtrl.text = total.toString();
            setStateDialog(() {});
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            titlePadding: const EdgeInsets.only(top: 25, left: 20, right: 20),
            title: Column(
              children: [
                if (item['imagen'] != null &&
                    item['imagen'].toString().isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: urlImagenOptimizada(item['imagen']),
                    height: 60,
                    fit: BoxFit.contain,
                  ),
                const SizedBox(height: 10),
                Text(
                  item['nombre'],
                  textAlign: TextAlign.center,
                  style: GoogleFonts.philosopher(
                    color: _textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 15, bottom: 15),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SwitchListTile(
                      title: Text(
                        '📦 Contar por Bultos',
                        style: GoogleFonts.dmSans(
                          color: Colors.orangeAccent,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      value: modoBulto,
                      activeColor: Colors.orangeAccent,
                      onChanged: (val) {
                        setStateDialog(() {
                          modoBulto = val;
                          if (!val) {
                            bultosCtrl.clear();
                            uniPorBultoCtrl.clear();
                            sueltasCtrl.clear();
                          }
                        });
                      },
                    ),
                  ),

                  if (modoBulto) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _inputCalculadora(
                            'Bultos',
                            bultosCtrl,
                            calcularTotalBultos,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'X',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _inputCalculadora(
                            'Unid. C/U',
                            uniPorBultoCtrl,
                            calcularTotalBultos,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 15, left: 5),
                          child: Text(
                            '+',
                            style: TextStyle(
                              color: _textMuted,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _inputCalculadora(
                            'Sueltas',
                            sueltasCtrl,
                            calcularTotalBultos,
                          ),
                        ),
                      ],
                    ),
                    Divider(color: _border, height: 30),
                  ],

                  TextField(
                    controller: cantDirectaCtrl,
                    readOnly: modoBulto,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.firaCode(
                      color: _colorMorado,
                      fontSize: 45,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: TextStyle(
                        color: _textMuted.withValues(alpha: 0.3),
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ],
              ),
            ),
            actionsAlignment: MainAxisAlignment.spaceEvenly,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  'CANCELAR',
                  style: GoogleFonts.dmSans(
                    color: _textMuted,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _colorMorado,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  if (cantDirectaCtrl.text.isNotEmpty) {
                    onGuardar(int.parse(cantDirectaCtrl.text));
                    Navigator.pop(context);
                  }
                },
                child: Text(
                  'CONFIRMAR CONTEO',
                  style: GoogleFonts.dmSans(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    cantDirectaCtrl.dispose();
    bultosCtrl.dispose();
    uniPorBultoCtrl.dispose();
    sueltasCtrl.dispose();
  }

  Widget _inputCalculadora(
    String label,
    TextEditingController ctrl,
    Function onChanged,
  ) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: _textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
      onChanged: (v) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: _textMuted, fontSize: 11),
        filled: true,
        fillColor: Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _CajaStat extends StatelessWidget {
  final String titulo;
  final String valor;
  final Color color;
  const _CajaStat(this.titulo, this.valor, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            valor,
            style: GoogleFonts.firaCode(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            titulo,
            style: GoogleFonts.dmSans(color: const Color(0xFF737B74), fontSize: 11),
          ),
        ],
      ),
    );
  }
}
