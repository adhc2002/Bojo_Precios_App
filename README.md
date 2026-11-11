# 🛒 Mi Bojo App - Productores Bojó

Aplicación móvil en **Flutter** para la Asociación Civil Agro Servicios Unión de Productores Bojó (Sanare, Estado Lara). Permite escanear productos, ver precios en tiempo real y armar el carrito antes de llegar a la caja.

**Versión actual:** 3.9.6+10

> **Repositorios hermanos:** este proyecto depende de [`bojo_mapa`](https://github.com/adhc2002/bojo_mapa) por ruta (`../bojo_mapa`). Clónalos juntos en la misma carpeta:
> ```bash
> git clone git@github.com:adhc2002/Bojo_Precios_App.git
> git clone git@github.com:adhc2002/bojo_mapa.git
> ```
> El panel administrativo vive en [`Admin_Bojo_Precios`](https://github.com/adhc2002/Admin_Bojo_Precios).

## 🚀 Características Principales

### Cliente
* **🔍 Escáner de precios:** Cámara para códigos de barras con respuesta instantánea, seguro de procesado (evita quedarse en espera), chip de estado y fallback de inventario con timeout.
* **⚖️ Unidades dinámicas:** Soporte por peso (Kg), unidades y presentaciones alternas (cajas, bultos de 12/24) leídas de cada producto.
* **🛒 Carrito inteligente:** Cálculo en tiempo real, persistencia en preferencias locales (`MemoriaApp`) y cantidades mínimas en tarjetas del catálogo con feedback háptico.
* **💱 Tasa multimoneda en vivo:** API REST para equivalencia Bs/$ con la tasa oficial del día.
* **☁️ Catálogo sincronizado:** Firestore con caché local (`InventarioService`: lookup O(1), caché por sede en prefs, refresco cada 5 min) y modo rápido offline.
* **🖼️ Optimización de imágenes:** Caché de red para catálogo y cartelera.

### Actualizaciones (OTA)
* **Banner y modal de actualización:** Firestore `configuracion_app/banner_emergente` con `activo`, `es_actualizacion`, `version_requerida`, `apk_url`, `obligatorio`.
* **Escucha en vivo:** Stream del documento de banner para mostrar el modal sin reiniciar.
* **Descarga en web:** Botón fijo "Descargar" en accesos rápidos (solo web), diálogo especial para iOS (APK para Android / App Store próximamente) y cooldown de 24 h para el banner web.

### Operaciones (asociados / delivery / caja)
* **📲 WhatsApp normalizado:** Helper compartido `normalizarTelefonoWhatsApp` — siempre `58` sin el `0` inicial (`0424...` → `58424...`), usado en delivery, centro de pedidos, flujo de caja, detalle de pedido y soporte.
* **📦 Límite de stock:** Límite individual por producto y global (`limite_stock_global` en `configuracion/sistema`).
* **💰 Flujo de caja:** Apertura/cierre, activos solo si `activo: true`, bandeja de caja con caché de pedidos.
* **🚚 Delivery:** Operativa con GPS y estados de pedido.

## 🛠️ Stack Tecnológico

* **Framework:** Flutter (Dart)
* **Backend / BD:** Firebase (Cloud Firestore)
* **Estado:** `StatefulWidgets` / `Streams` + servicios singleton (`InventarioService`, `MemoriaApp`)
* **Integraciones:** `mobile_scanner`, `cached_network_image`, `url_launcher`, `http`, `dio` (OTA)

## 📂 Estructura clave

```
lib/
├── helpers/whatsapp_helper.dart      # Normalización de teléfonos wa.me
├── models/                          # Producto, Pedido, Caja, etc.
├── screens/
│   ├── associate/                   # Delivery, caja, centro de pedidos
│   ├── client/                      # Catálogo, carrito, checkout, pedidos
│   └── shared/                      # Welcome (OTA), escáner, splash
├── services/                        # Inventario, pedidos, caja, sesión, OTA
└── widgets/catalogo/                # Tarjetas y UI del catálogo
```

## 📱 Cómo correr este proyecto

1. Clona este repositorio.
2. Instala Flutter 3.0+.
3. Instala dependencias:
   ```bash
   flutter pub get
   ```
4. Conecta dispositivo/emulador:
   ```bash
   flutter run
   ```

## 🔐 Configuración de Base de Datos

Por seguridad, `google-services.json` y `firebase_options.dart` están excluidos del repositorio.

1. Crea un proyecto en [Firebase Console](https://console.firebase.google.com/).
2. Habilita **Cloud Firestore**.
3. Registra la app y coloca tu `google-services.json` en `android/app/`.
4. Colecciones usadas: `productos`, `configuracion/sistema`, `configuracion_app/banner_emergente`, `configuracion_app/principal`, `pedidos`, `cajas_abiertas`, `asociados`, `reportes_codigos`.

## 🧱 Backend (Cloud Functions)

Código en `functions/index.js`, región `us-central1`, runtime Node 22. Se despliega con:

```bash
firebase deploy --only functions --project productores-bojo
```

| Función | Uso |
|---|---|
| `iniciarSesionCliente` / `registrarCliente` | Alta y acceso del cliente |
| `iniciarSesionSocio` | Acceso del asociado con cédula + PIN |
| `definirPinAsociado` | El admin define/restablece el PIN (hash scrypt, solo admin activo) |
| `migrarCredencialesAsociados` | Migra PIN en texto claro a `asociado_credenciales` |
| `consultarDisponibilidadDelivery` | Disponibilidad de reparto para el checkout |
| `consultarDeliveriesDisponibles` | Lista de deliveries para el asociado |
| `marcarDeliveryDisponibleTrasEntrega` | Devuelve el delivery a disponible al cerrar la entrega |

**Reglas de Firestore:** `asociado_credenciales` e `intentos_login_socios` son `allow read, write: if false` (solo Admin SDK). El acceso del cliente a sus pedidos se resuelve con `esClienteVinculado(cédula)`, porque con Google Sign-In el `request.auth.uid` es el UID de Google y no la cédula.

## 📦 Actualización OTA (desde admin)

En **Centro de Mando OTA** (bojo_admin):
- `activo`: ON
- `es_actualizacion`: ON
- `version_requerida`: `3.9.6` (mayor que la del usuario, p. ej. 3.9.5)
- `apk_url`: URL directa del APK
- `obligatorio`: opcional (bloquea el uso hasta actualizar)

Los APK se publican en Firebase Storage y se ignoran en git (`releases/` en `.gitignore`).

## 📋 Historial de mejoras

| Fecha | Mejora |
|---|---|
| 2026-11 | Cloud Functions: 8 invocables nuevos y runtime Node 20 → 22 |
| 2026-11 | `firestore.rules` endurecidas: `esClienteVinculado`, credenciales de socios bloqueadas |
| 2026-11 | Cabeceras de seguridad en Hosting (CSP, `X-Frame-Options`, `nosniff`, `Permissions-Policy`) |
| 2026-11 | Login de cliente con Google y PIN de socios con scrypt (`definirPinAsociado`) |
| 2026-11 | Validación de cliente y contraseña en helpers + `test/cliente_validation_test.dart` |
| 2026-11 | Perfil de cliente: foto de perfil por Cloudinary y selector de ubicación en mapa |
| 2026-11 | Punto de entrega en el mapa comunitario (`bojo_mapa`) con clave de Google Maps en Manifest |
| 2026-10 | Checkout: flete por zona, conteo de bultos y errores traducidos a mensajes accionables |
| 2026-10 | `InventarioService` versionado: sirve caché sin releer `productos` si el catálogo no cambió |
| 2026-10 | Catálogo: caché de Firestore con reintento de red independiente (no aborta la carga) |
| 2026-10 | Selector de presentaciones en tarjetas del catálogo |
| 2026-10 | Hero de novedades sin duplicado (primer anuncio solo en el Hero) |
| 2026-09 | Normalización WhatsApp `+58`; helper compartido en 5 pantallas |
| 2026-09 | OTA en vivo + botón Descargar fijo + diálogo APK iOS + cooldown banner web |
| 2026-09 | Escáner: seguro de procesado, chip de estado, fallback de inventario |
| 2026-09 | `InventarioService` (caché O(1) por sede) y `MemoriaApp` (carrito persistente) |
| 2026-09 | Límite de stock individual/global, delivery obligatorio con GPS |
| 2026-09 | Catálogo cache-first, tarjetas con `AnimatedSwitcher` y cantidades hápticas |
| 2026-04 | Primer commit, escáner de precios, catálogo Firestore, tasa multimoneda |
