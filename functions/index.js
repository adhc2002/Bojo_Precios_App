const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();
const messaging = admin.messaging();

const TITULOS = {
  nuevoPedido: "Nuevo pedido",
  pagoReportado: "Pago reportado",
  pagoConfirmado: "Pago confirmado",
  pagoRechazado: "Pago rechazado",
  preparando: "Preparando tu mercado",
  preparado: "Pedido preparado",
  faltante: "Producto no disponible",
  procesadoEnCaja: "Factura procesada",
  listoParaRetiro: "Listo para retirar",
  asignadoADelivery: "Asignado a delivery",
  enRuta: "Tu pedido va en camino",
  entregado: "Pedido entregado",
  finalizado: "Pedido finalizado",
  cancelado: "Pedido cancelado",
  general: "Mi Bojó",
};

const ICONOS = {
  nuevoPedido: "🛒",
  pagoReportado: "🧾",
  pagoConfirmado: "✅",
  pagoRechazado: "❌",
  preparando: "📦",
  preparado: "✅",
  faltante: "⚠️",
  procesadoEnCaja: "🧾",
  listoParaRetiro: "🏪",
  asignadoADelivery: "🛵",
  enRuta: "🛵",
  entregado: "✅",
  finalizado: "🎉",
  cancelado: "🚫",
  general: "🔔",
};

exports.enviarNotificacionPush = functions.firestore
  .document("notificaciones/{notifId}")
  .onCreate(async (snap, context) => {
    const notifData = snap.data();
    const usuarioId = notifData.usuario_id;
    const tipo = notifData.tipo || "general";
    const titulo = notifData.titulo || TITULOS[tipo] || "Mi Bojó";
    const cuerpo = notifData.cuerpo || "";
    const pedidoId = notifData.pedido_id || "";
    const pedidoCodigo = notifData.pedido_codigo || "";

    console.log("Notificación " + tipo + " para usuario: " + usuarioId);

    const dispositivosSnap = await db
      .collection("dispositivos")
      .where("usuario_id", "==", usuarioId)
      .where("activo", "==", true)
      .get();

    const tokens = [];

    dispositivosSnap.forEach((doc) => {
      const token = doc.data().fcm_token;
      if (token && token.length > 0) tokens.push(token);
    });

    if (tokens.length === 0) {
      const asociado = await db.collection("asociados").doc(usuarioId).get();
      const legacyToken = asociado.exists ? asociado.data().fcm_token : null;
      if (legacyToken && legacyToken.length > 0) tokens.push(legacyToken);
    }

    if (tokens.length === 0) {
      console.log("No hay tokens activos para " + usuarioId);
      return null;
    }


    console.log("Enviando a " + tokens.length + " dispositivo(s) de " + usuarioId);

    const icono = ICONOS[tipo] || "🔔";

    const mensaje = {
      notification: {
        title: icono + " " + titulo,
        body: cuerpo,
      },
      data: {
        tipo: tipo,
        pedido_id: pedidoId,
        pedido_codigo: pedidoCodigo,
        click_action: "FLUTTER_NOTIFICATION_CLICK",
      },
      tokens: tokens,
    };

    try {
      const response = await messaging.sendEachForMulticast(mensaje);
      console.log("Enviados: " + response.successCount + " / " + tokens.length);

      response.responses.forEach((resp, idx) => {
        if (!resp.success && resp.error) {
          console.log("Token fallido: " + resp.error.message);
          if (
            resp.error.code === "messaging/invalid-registration-token" ||
            resp.error.code === "messaging/registration-token-not-registered"
          ) {
            desactivarToken(tokens[idx]);
          }
        }
      });

      return null;
    } catch (error) {
      console.error("Error enviando FCM: " + error.message);
      return null;
    }
  });

async function desactivarToken(token) {
  try {
    const snap = await db
      .collection("dispositivos")
      .where("fcm_token", "==", token)
      .get();

    const batch = db.batch();
    snap.forEach((doc) => {
      batch.update(doc.ref, { activo: false, fcm_token: null });
      console.log("Dispositivo desactivado: " + doc.id);
    });
    await batch.commit();
  } catch (e) {
    console.error("Error desactivando token: " + e.message);
  }
}
