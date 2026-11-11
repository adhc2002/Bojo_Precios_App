// Bootstrap propio de Flutter para la web de Mi Bojo.
//
// Este archivo reemplaza al que genera Flutter por defecto. La unica
// diferencia es que NO se pasa serviceWorkerSettings: sin eso, Flutter deja
// de intentar registrar flutter_service_worker.js, que peleaba por el
// mismo alcance / con firebase-messaging-sw.js (el de las notificaciones).
//
// Como solo puede haber un service worker por alcance, ganaba el de
// notificaciones y la pagina quedaba sin cache: cada visita volvia a bajar
// main.dart.js (1.4 MB) y canvaskit (2.1 MB). Ese cache ahora lo lleva
// firebase-messaging-sw.js, que ademas de las notificaciones sirve esos
// archivos desde cache.
//
// OJO: no escribir los marcadores de sustitucion de Flutter (llaves dobles
// con el nombre de la variable) dentro de comentarios, porque Flutter los
// reemplaza igual y el archivo queda con sintaxis rota.
{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load();
