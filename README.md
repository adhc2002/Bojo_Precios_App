# 🛒 Mi Bojo App - Productores Bojó

Una aplicación móvil nativa desarrollada en **Flutter** diseñada para modernizar y optimizar la experiencia de compra en la Asociación Civil Agro Servicios Unión de Productores Bojó (Sanare, Estado Lara).

Esta herramienta empodera a los clientes de la cooperativa permitiéndoles escanear productos, conocer precios justos en tiempo real y armar su carrito de compras de manera inteligente antes de llegar a la caja.

## 🚀 Características Principales (Features)

* **🔍 Escáner de Precios Integrado:** Utiliza la cámara del dispositivo para leer códigos de barras y mostrar información instantánea del producto.
* **⚖️ Gestión de Unidades Dinámicas:** Soporte complejo para ventas por peso (Kg), unidades individuales o presentaciones alternas (Cajas, Bultos de 12/24), leyendo la configuración independiente de cada producto.
* **🛒 Carrito de Compras Inteligente:** Cálculo en tiempo real del total a pagar, previniendo sorpresas en caja y agilizando el proceso de facturación.
* **💱 Tasa Multimoneda en Vivo:** Consumo de API REST para obtener y calcular el equivalente de los precios (Bs / $) basados en la tasa oficial del día.
* **☁️ Catálogo Sincronizado en la Nube:** Integración con Firebase (Cloud Firestore) vía Streams para mostrar el inventario, precios y disponibilidad en tiempo real (Offline-first / Caché habilitado).
* **🖼️ Optimización de Imágenes:** Uso de caché virtual para la carga de imágenes del catálogo y la cartelera informativa, reduciendo el consumo de datos de los usuarios.

## 🛠️ Stack Tecnológico

* **Framework:** Flutter (Dart)
* **Backend / Base de Datos:** Firebase (Cloud Firestore)
* **Arquitectura y Estado:** Gestión de estado nativa (`StatefulWidgets` / `Streams`) adaptada para alto rendimiento en lecturas de bases de datos no relacionales.
* **Integraciones Clave:** `mobile_scanner` (Lectura QR/Barras), `cached_network_image` (Optimización visual), `http` (Peticiones REST).

## 🧠 Notas del Desarrollador / Metodología

Este proyecto fue diseñado con un enfoque principal en la **resolución del problema logístico** de la cooperativa. Como líder del proyecto, mi trabajo se centró en:
1.  Diseñar la arquitectura de la base de datos en Firebase.
2.  Estructurar la lógica de negocio (manejo de inventario, conversión de divisas y variantes de productos).
3.  Diseñar una interfaz de usuario (UI) minimalista y directa para un público diverso.

> **Nota sobre el desarrollo:** Para la escritura del código fuente, refactorización y resolución rápida de bugs, me apoyé en herramientas modernas de Inteligencia Artificial (LLMs). Esta metodología me permitió traducir la lógica de negocio y la arquitectura que diseñé en un producto funcional en tiempo récord, manteniendo un estándar de código limpio y optimizado para producción.

## 📱 Cómo correr este proyecto

1. Clona este repositorio.
2. Asegúrate de tener Flutter instalado y actualizado (Versión 3.0+).
3. Ejecuta el comando para instalar las dependencias:
   ```bash
   flutter pub get
4.Conecta tu dispositivo o emulador y ejecuta:
   ```Bash```
   flutter run

## 🔐 Configuración de Base de Datos (Para Revisión)

Por motivos de seguridad, los archivos de configuración de Firebase (`google-services.json` y `firebase_options.dart`) han sido excluidos de este repositorio.

Para compilar y probar la aplicación localmente:
1. Crea un nuevo proyecto de prueba en [Firebase Console](https://console.firebase.google.com/).
2. Habilita **Cloud Firestore**.
3. Registra una aplicación Android/iOS y descarga tu propio archivo `google-services.json`.
4. Colócalo en la ruta `android/app/`.
5. (Opcional) Crea una colección llamada `productos` con un documento de prueba para ver el catálogo en acción.


