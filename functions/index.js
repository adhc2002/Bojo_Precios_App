const functions = require("firebase-functions");
const admin = require("firebase-admin");
const crypto = require("crypto");

admin.initializeApp();
const db = admin.firestore();
const messaging = admin.messaging();

function callableError(code, message) {
  return new functions.https.HttpsError(code, message);
}

function validCustomerId(value) {
  return typeof value === "string" && /^\d{6,10}$/.test(value);
}

function validUsername(value) {
  return typeof value === "string" && /^[a-z0-9._]{4,20}$/.test(value);
}

function validPasswordHash(value) {
  return typeof value === "string" && /^[a-f0-9]{64}$/i.test(value);
}

function hashAssociatePin(pin) {
  const salt = crypto.randomBytes(16).toString("base64url");
  const hash = crypto.scryptSync(pin, salt, 64).toString("base64");
  return { salt, hash, algorithm: "scrypt" };
}

async function requireActiveAdmin(context) {
  const uid = context.auth?.uid;
  if (!uid) throw callableError("unauthenticated", "Inicia sesiÃ³n como administrador.");
  const adminDoc = await db.collection("asociados").doc(uid).get();
  if (!adminDoc.exists || adminDoc.get("activo") !== true || adminDoc.get("rol") !== "admin") {
    throw callableError("permission-denied", "Esta acciÃ³n requiere una cuenta Admin activa.");
  }
  return uid;
}

function normalizeAssociateFunctions(profile) {
  if (Array.isArray(profile.funciones) && profile.funciones.length > 0) {
    return [...new Set(profile.funciones.map((item) => String(item).trim().toLowerCase()).filter(Boolean))];
  }
  const role = String(profile.rol || "").trim().toLowerCase();
  if (role === "cajero") return ["caja"];
  if (role === "asociado" || !role) return ["inventario"];
  return [role];
}

async function assertAssociateLoginNotThrottled(identifier, context) {
  const ip = String(context.rawRequest?.ip || "desconocido");
  const key = crypto.createHash("sha256").update(`${identifier.toLowerCase()}|${ip}`).digest("hex");
  const ref = db.collection("intentos_login_socios").doc(key);
  const snap = await ref.get();
  const data = snap.exists ? snap.data() || {} : {};
  const blockedUntil = Number(data.blocked_until_ms || 0);
  if (blockedUntil > Date.now()) {
    throw callableError("resource-exhausted", "Demasiados intentos. Espera 15 minutos e intÃ©ntalo de nuevo.");
  }
  return ref;
}

async function recordAssociateLoginFailure(ref) {
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const now = Date.now();
    const data = snap.exists ? snap.data() || {} : {};
    const start = Number(data.window_start_ms || 0);
    const withinWindow = now - start < 15 * 60 * 1000;
    const failures = withinWindow ? Number(data.failed_count || 0) + 1 : 1;
    tx.set(ref, {
      window_start_ms: withinWindow ? start : now,
      failed_count: failures,
      blocked_until_ms: failures >= 6 ? now + 15 * 60 * 1000 : 0,
    });
  });
}

function verifyAssociatePin(pin, credential) {
  if (credential.algorithm !== "scrypt" || typeof credential.salt !== "string" ||
      typeof credential.hash !== "string") return false;
  const expected = Buffer.from(credential.hash, "base64");
  if (expected.length !== 64) return false;
  const actual = crypto.scryptSync(pin, credential.salt, 64);
  return crypto.timingSafeEqual(actual, expected);
}

// Registration and password login are performed server-side so no client can
// read private customer profiles or claim another customer's UID.
exports.registrarCliente = functions.https.onCall(async (data) => {
  const profile = data && data.perfil;
  if (!profile || !validCustomerId(profile.cedula) ||
      !validUsername(profile.usuario) || profile.usuario !== profile.usuario_normalizado ||
      !validPasswordHash(profile.contrasena_hash)) {
    throw callableError("invalid-argument", "Datos de registro invÃ¡lidos.");
  }
  const requiredStrings = ["nombre", "nombres", "apellidos", "celular", "direccion"];
  if (requiredStrings.some((key) => typeof profile[key] !== "string" || profile[key].trim().length === 0)) {
    throw callableError("invalid-argument", "Completa los datos obligatorios del perfil.");
  }

  const zoneId = typeof profile.zona_id === "string" ? profile.zona_id.trim() : "";
  const suggestedZone = typeof profile.zona_sugerida === "string" ? profile.zona_sugerida.trim() : "";
  const suggestedDetail = typeof profile.zona_detalle_sugerido === "string" ? profile.zona_detalle_sugerido.trim() : "";
  if (zoneId && zoneId.length > 150) {
    throw callableError("invalid-argument", "La zona seleccionada no es vÃ¡lida.");
  }
  if (!zoneId && (suggestedZone.length < 2 || suggestedZone.length > 100 || suggestedDetail.length > 300)) {
    throw callableError("invalid-argument", "Selecciona una zona activa o escribe el nombre de la zona que deseas sugerir.");
  }

  const cedula = profile.cedula;
  const usuario = profile.usuario;
  const customerRef = db.collection("clientes_app").doc(cedula);
  const usernameRef = db.collection("clientes_usuarios").doc(usuario);
  const zoneRef = zoneId ? db.collection("delivery_zonas").doc(zoneId) : null;
  const suggestionRef = !zoneId ? db.collection("solicitudes_zonas_delivery").doc() : null;
  const allowed = [
    "cedula", "nombre", "nombres", "apellidos", "usuario", "usuario_normalizado",
    "foto_perfil_url", "celular", "direccion", "zona_id", "zona_nombre", "zona_sugerida",
    "zona_detalle_sugerido", "zona_pendiente_revision", "estado",
    "municipio", "parroquia", "caserio", "email", "referencia_entrega", "contrasena_hash",
    "fcm_token", "ubicacion_link", "latitud", "longitud", "terminos_aceptados",
    "fecha_aceptacion_terminos", "perfil_actualizado_en",
  ];
  const cleanProfile = {};
  for (const key of allowed) {
    if (Object.prototype.hasOwnProperty.call(profile, key)) cleanProfile[key] = profile[key];
  }
  cleanProfile.uid = cedula;
  cleanProfile.fecha_registro = admin.firestore.FieldValue.serverTimestamp();

  await db.runTransaction(async (tx) => {
    const [customer, usernameDoc, zone] = await Promise.all([
      tx.get(customerRef), tx.get(usernameRef), zoneRef ? tx.get(zoneRef) : Promise.resolve(null),
    ]);
    if (customer.exists) throw callableError("already-exists", "Esta cÃ©dula ya estÃ¡ registrada.");
    if (usernameDoc.exists) throw callableError("already-exists", "Ese nombre de usuario ya estÃ¡ en uso.");
    if (zoneRef && (!zone?.exists || zone.get("activo") === false)) {
      throw callableError("failed-precondition", "La zona de entrega seleccionada ya no estÃ¡ disponible.");
    }
    if (zone) cleanProfile.zona_nombre = zone.get("nombre") || profile.zona_nombre || "";
    if (!zoneRef) {
      cleanProfile.zona_id = "";
      cleanProfile.zona_nombre = suggestedZone;
      cleanProfile.zona_sugerida = suggestedZone;
      cleanProfile.zona_detalle_sugerido = suggestedDetail;
      cleanProfile.zona_pendiente_revision = true;
    } else {
      cleanProfile.zona_pendiente_revision = false;
      delete cleanProfile.zona_sugerida;
      delete cleanProfile.zona_detalle_sugerido;
    }
    tx.create(customerRef, cleanProfile);
    tx.create(usernameRef, {
      cedula,
      usuario,
      creado_en: admin.firestore.FieldValue.serverTimestamp(),
    });
    if (suggestionRef) {
      tx.create(suggestionRef, {
        zona_sugerida: suggestedZone,
        detalle: suggestedDetail,
        cedula_cliente: cedula,
        nombre_cliente: profile.nombre.trim(),
        estado: "pendiente",
        fecha: admin.firestore.FieldValue.serverTimestamp(),
      });
    }
  });

  return { token: await admin.auth().createCustomToken(cedula), cedula };
});

// The app receives only anonymous availability counts/zones; associate records
// (including PINs and personal data) remain private to authenticated staff.
exports.consultarDisponibilidadDelivery = functions.https.onCall(async (data) => {
  const sede = typeof data?.sede === "string" ? data.sede.trim() : "";
  if (!sede || sede.length > 60) {
    throw callableError("invalid-argument", "Selecciona una sede vÃ¡lida.");
  }

  const associates = await db.collection("asociados")
    .where("activo", "==", true)
    .where("sede", "==", sede)
    .get();

  const available = [];
  associates.forEach((doc) => {
    const associate = doc.data();
    const functionsList = Array.isArray(associate.funciones)
      ? associate.funciones.map((value) => String(value).trim().toLowerCase())
      : [];
    const delivery = associate.delivery && typeof associate.delivery === "object"
      ? associate.delivery
      : {};
    const enabled = delivery.habilitado === true || functionsList.includes("delivery") ||
      String(associate.rol || "").trim().toLowerCase() === "delivery";
    if (!enabled || delivery.disponible !== true) return;
    const zones = Array.isArray(delivery.zona_ids)
      ? delivery.zona_ids.map((value) => String(value))
      : [];
    available.push({ zona_ids: zones });
  });

  return { disponibles: available };
});

// Delivery assignment needs limited associate information, never their PINs.
// The caller must be an active associate; Admin SDK keeps the credential
// collection inaccessible from app clients.
exports.consultarDeliveriesDisponibles = functions.https.onCall(async (data, context) => {
  const uid = context.auth?.uid;
  if (!uid) throw callableError("unauthenticated", "Inicia sesiÃ³n como socio.");
  const requester = await db.collection("asociados").doc(uid).get();
  if (!requester.exists || requester.get("activo") !== true) {
    throw callableError("permission-denied", "Se requiere un asociado activo.");
  }

  const requestedId = typeof data?.deliveryId === "string" ? data.deliveryId.trim() : "";
  const wantedSede = typeof data?.sede === "string" ? data.sede.trim().toLowerCase() : "";
  const wantedZone = typeof data?.zona === "string" ? data.zona.trim().toLowerCase() : "";
  let docs;
  if (requestedId) {
    const doc = await db.collection("asociados").doc(requestedId).get();
    docs = doc.exists ? [doc] : [];
  } else {
    const snapshot = await db.collection("asociados").limit(250).get();
    docs = snapshot.docs;
  }

  const zoneNames = new Map();
  const result = [];
  for (const doc of docs) {
    const associate = doc.data();
    if (associate.activo !== true) continue;
    const functionsList = normalizeAssociateFunctions(associate);
    const rawDelivery = associate.delivery && typeof associate.delivery === "object"
      ? associate.delivery
      : {};
    const enabled = rawDelivery.habilitado === true || functionsList.includes("delivery");
    if (!enabled || rawDelivery.disponible !== true) continue;

    const associateSede = String(associate.sede || "").trim().toLowerCase();
    if (wantedSede && associateSede && associateSede !== wantedSede) continue;

    const zoneIds = Array.isArray(rawDelivery.zona_ids)
      ? rawDelivery.zona_ids.map((value) => String(value).trim().toLowerCase())
      : [];
    const zoneLabels = Array.isArray(rawDelivery.zonas)
      ? rawDelivery.zonas.map((value) => String(value).trim().toLowerCase())
      : [];
    if (wantedZone && zoneIds.length > 0 &&
        !zoneIds.includes(wantedZone) && !zoneLabels.includes(wantedZone)) {
      if (zoneNames.size === 0) {
        const zones = await db.collection("delivery_zonas").get();
        zones.forEach((zone) => {
          const name = String(zone.data().nombre || zone.data().zona || zone.data().name || "")
            .trim().toLowerCase();
          if (name) zoneNames.set(zone.id.toLowerCase(), name);
        });
      }
      const matchesName = zoneIds.some((id) => zoneNames.get(id) === wantedZone);
      if (!matchesName) continue;
    } else if (wantedZone && zoneIds.length === 0 && zoneLabels.length > 0 &&
        !zoneLabels.includes(wantedZone)) {
      continue;
    }

    result.push({
      id: doc.id,
      nombre: String(associate.nombre || "Sin nombre"),
      sede: String(associate.sede || ""),
      whatsapp: String(associate.whatsapp || ""),
      vehiculo: String(rawDelivery.vehiculo || ""),
      placa: String(rawDelivery.placa || ""),
      zona_ids: zoneIds,
    });
  }

  result.sort((a, b) => a.nombre.toLowerCase().localeCompare(b.nombre.toLowerCase()));
  return { deliveries: result };
});

exports.marcarDeliveryDisponibleTrasEntrega = functions.https.onCall(async (data, context) => {
  const uid = context.auth?.uid;
  if (!uid) throw callableError("unauthenticated", "Inicia sesiÃ³n para continuar.");
  const pedidoId = typeof data?.pedidoId === "string" ? data.pedidoId.trim() : "";
  if (!pedidoId || pedidoId.length > 150) {
    throw callableError("invalid-argument", "El pedido no es vÃ¡lido.");
  }
  const pedidoRef = db.collection("pedidos").doc(pedidoId);
  const pedido = await pedidoRef.get();
  if (!pedido.exists || pedido.get("tipo") !== "delivery" ||
      !["entregado", "finalizado"].includes(pedido.get("estado"))) {
    throw callableError("failed-precondition", "El pedido aÃºn no consta como entregado.");
  }

  const deliveryId = String(pedido.get("delivery_asignado_id") || pedido.get("repartidor_id") || "");
  const caller = await db.collection("asociados").doc(uid).get();
  const esAdmin = caller.exists && caller.get("activo") === true && caller.get("rol") === "admin";
  if (!deliveryId || (uid !== deliveryId && uid !== pedido.get("cliente_cedula") && !esAdmin)) {
    throw callableError("permission-denied", "No tienes autorizaciÃ³n para cerrar esta entrega.");
  }

  await db.collection("asociados").doc(deliveryId).update({
    "delivery.disponible": true,
    "delivery.ultimo_estado": "disponible",
    updated_at: admin.firestore.FieldValue.serverTimestamp(),
  });
  return { actualizado: true };
});

exports.migrarCredencialesAsociados = functions.https.onCall(async (_data, context) => {
  await requireActiveAdmin(context);
  const snapshot = await db.collection("asociados").get();
  let batch = db.batch();
  let writes = 0;
  let migrated = 0;

  const commit = async () => {
    if (writes === 0) return;
    await batch.commit();
    batch = db.batch();
    writes = 0;
  };

  for (const associate of snapshot.docs) {
    const pin = associate.data().clave;
    if (typeof pin !== "string" || pin.trim().length === 0) continue;
    const credentialRef = db.collection("asociado_credenciales").doc(associate.id);
    batch.set(credentialRef, {
      ...hashAssociatePin(pin.trim()),
      actualizado_en: admin.firestore.FieldValue.serverTimestamp(),
    });
    batch.update(associate.ref, {
      clave: admin.firestore.FieldValue.delete(),
      credencial_actualizada_en: admin.firestore.FieldValue.serverTimestamp(),
    });
    writes += 2;
    migrated++;
    if (writes >= 400) await commit();
  }
  await commit();
  return { migrated, total: snapshot.size };
});

exports.definirPinAsociado = functions.https.onCall(async (data, context) => {
  await requireActiveAdmin(context);
  const id = typeof data?.asociadoId === "string" ? data.asociadoId.trim() : "";
  const pin = typeof data?.pin === "string" ? data.pin.trim() : "";
  if (!id || id.length > 150 || pin.length < 4 || pin.length > 64) {
    throw callableError("invalid-argument", "El PIN debe tener entre 4 y 64 caracteres.");
  }

  const associateRef = db.collection("asociados").doc(id);
  const credentialRef = db.collection("asociado_credenciales").doc(id);
  const associate = await associateRef.get();
  if (!associate.exists) throw callableError("not-found", "No se encontrÃ³ el asociado.");

  await db.runTransaction(async (tx) => {
    tx.set(credentialRef, {
      ...hashAssociatePin(pin),
      actualizado_en: admin.firestore.FieldValue.serverTimestamp(),
    });
    tx.update(associateRef, {
      clave: admin.firestore.FieldValue.delete(),
      credencial_actualizada_en: admin.firestore.FieldValue.serverTimestamp(),
    });
  });
  return { actualizado: true };
});

exports.iniciarSesionSocio = functions.https.onCall(async (data, context) => {
  const identifier = typeof data?.cedula === "string" ? data.cedula.trim() : "";
  const pin = typeof data?.pin === "string" ? data.pin.trim() : "";
  if (!identifier || identifier.length > 80 || !pin || pin.length > 64) {
    throw callableError("invalid-argument", "Ingresa la cÃ©dula y el PIN.");
  }
  const attemptsRef = await assertAssociateLoginNotThrottled(identifier, context);

  const associateQuery = await db.collection("asociados")
    .where("cedula", "==", identifier)
    .limit(1)
    .get();
  let doc = associateQuery.docs[0];
  if (!doc) {
    const byId = await db.collection("asociados").doc(identifier).get();
    if (byId.exists) doc = byId;
  }
  if (!doc || doc.get("activo") !== true) {
    await recordAssociateLoginFailure(attemptsRef);
    throw callableError("unauthenticated", "CÃ©dula o PIN incorrectos.");
  }

  const credential = await db.collection("asociado_credenciales").doc(doc.id).get();
  if (!credential.exists) {
    throw callableError("failed-precondition", "Admin debe migrar o restablecer el PIN de este asociado.");
  }
  if (!verifyAssociatePin(pin, credential.data() || {})) {
    await recordAssociateLoginFailure(attemptsRef);
    throw callableError("unauthenticated", "CÃ©dula o PIN incorrectos.");
  }
  await attemptsRef.delete();

  const profile = doc.data() || {};
  const delivery = profile.delivery && typeof profile.delivery === "object"
    ? profile.delivery
    : {};
  return {
    token: await admin.auth().createCustomToken(doc.id, { tipo_usuario: "socio" }),
    id: doc.id,
    nombre: String(profile.nombre || "Asociado"),
    rol: String(profile.rol || "inventario"),
    sede: String(profile.sede || "Sanare"),
    funciones: normalizeAssociateFunctions(profile),
    deliveryHabilitado: delivery.habilitado === true,
    deliveryDisponible: delivery.disponible === true,
  };
});

exports.iniciarSesionCliente = functions.https.onCall(async (data) => {
  const identificador = typeof data?.identificador === "string" ? data.identificador.trim().toLowerCase() : "";
  const hash = data?.contrasena_hash;
  if (!identificador || !validPasswordHash(hash)) {
    throw callableError("invalid-argument", "Usuario o contraseÃ±a invÃ¡lidos.");
  }

  let cedula = identificador;
  if (!validCustomerId(cedula)) {
    if (!validUsername(identificador)) throw callableError("unauthenticated", "Usuario o contraseÃ±a incorrectos.");
    const username = await db.collection("clientes_usuarios").doc(identificador).get();
    cedula = username.exists ? username.get("cedula") : "";
  }
  if (!validCustomerId(cedula)) throw callableError("unauthenticated", "Usuario o contraseÃ±a incorrectos.");

  const customer = await db.collection("clientes_app").doc(cedula).get();
  const savedHash = customer.exists ? customer.get("contrasena_hash") : null;
  const supplied = Buffer.from(String(hash).toLowerCase());
  const saved = Buffer.from(typeof savedHash === "string" ? savedHash.toLowerCase() : "");
  if (!customer.exists || supplied.length !== saved.length || !crypto.timingSafeEqual(supplied, saved)) {
    throw callableError("unauthenticated", "Usuario o contraseÃ±a incorrectos.");
  }

  return { token: await admin.auth().createCustomToken(cedula), cedula };
});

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
  general: "Mi BojÃ³",
};

const ICONOS = {
  nuevoPedido: "ðŸ›’",
  pagoReportado: "ðŸ§¾",
  pagoConfirmado: "âœ…",
  pagoRechazado: "âŒ",
  preparando: "ðŸ“¦",
  preparado: "âœ…",
  faltante: "âš ï¸",
  procesadoEnCaja: "ðŸ§¾",
  listoParaRetiro: "ðŸª",
  asignadoADelivery: "ðŸ›µ",
  enRuta: "ðŸ›µ",
  entregado: "âœ…",
  finalizado: "ðŸŽ‰",
  cancelado: "ðŸš«",
  general: "ðŸ””",
};

exports.enviarNotificacionPush = functions.firestore
  .document("notificaciones/{notifId}")
  .onCreate(async (snap, context) => {
    const notifData = snap.data();
    const usuarioId = notifData.usuario_id;
    const tipo = notifData.tipo || "general";
    const titulo = notifData.titulo || TITULOS[tipo] || "Mi BojÃ³";
    const cuerpo = notifData.cuerpo || "";
    const pedidoId = notifData.pedido_id || "";
    const pedidoCodigo = notifData.pedido_codigo || "";

    console.log("NotificaciÃ³n " + tipo + " para usuario: " + usuarioId);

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

    const icono = ICONOS[tipo] || "ðŸ””";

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

