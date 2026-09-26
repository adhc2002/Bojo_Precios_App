# 🛒 Mi Bojo App - Productores Bojó

Aplicación móvil en **Flutter** para la Asociación Civil Agro Servicios Unión de Productores Bojó (Sanare, Estado Lara). Permite escanear productos, ver precios en tiempo real y armar el carrito antes de llegar a la caja.

**Versión actual:** 3.8.3+3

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

## 📦 Actualización OTA (desde admin)

En **Centro de Mando OTA** (bojo_admin):
- `activo`: ON
- `es_actualizacion`: ON
- `version_requerida`: `3.8.3` (mayor que la del usuario, p. ej. 3.8.1)
- `apk_url`: URL directa del APK
- `obligatorio`: opcional (bloquea el uso hasta actualizar)

## 📋 Historial de mejoras

| Fecha | Mejora |
|---|---|
| 2026-09 | Normalización WhatsApp `+58`; helper compartido en 5 pantallas |
| 2026-09 | OTA en vivo + botón Descargar fijo + diálogo APK iOS + cooldown banner web |
| 2026-09 | Escáner: seguro de procesado, chip de estado, fallback de inventario |
| 2026-09 | `InventarioService` (caché O(1) por sede) y `MemoriaApp` (carrito persistente) |
| 2026-09 | Límite de stock individual/global, delivery obligatorio con GPS |
| 2026-09 | Catálogo cache-first, tarjetas con `AnimatedSwitcher` y cantidades hápticas |
| 2026-04 | Primer commit, escáner de precios, catálogo Firestore, tasa multimoneda |
