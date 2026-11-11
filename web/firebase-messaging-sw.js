importScripts('https://www.gstatic.com/firebasejs/11.0.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.0.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: "AIzaSyBCkBSG4WfbM2dPg20pvk5yNvICk4iIJKE",
  authDomain: "productores-bojo.firebaseapp.com",
  projectId: "productores-bojo",
  storageBucket: "productores-bojo.firebasestorage.app",
  messagingSenderId: "617245435317",
  appId: "1:617245435317:web:3717f4bf4d7c24c3cba5fc",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log('[SW] Background message:', payload);
  const notificationTitle = payload.notification?.title || 'Mi Bojó';
  const notificationOptions = {
    body: payload.notification?.body || '',
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    tag: payload.data?.pedido_id || 'general',
    data: payload.data,
  };

  self.registration.showNotification(notificationTitle, notificationOptions);
});

// ---------------------------------------------------------------------------
// Caché de los archivos pesados de Flutter.
//
// Este service worker es el único con alcance '/', así que además de manejar
// las notificaciones se encarga de servir desde caché los archivos que más
// pesan: main.dart.js (1.4 MB comprimido), el motor canvaskit y los assets.
//
// Se usa la estrategia "stale-while-revalidate": si ya está en caché se
// responde de inmediato (sin esperar a la red) y en segundo plano se pide la
// versión nueva por si hubo un despliegue. Así la segunda visita arranca casi
// instantánea y igual se actualiza solo.
// ---------------------------------------------------------------------------
const CACHE_ESTATICOS = 'bojo-estaticos-v1';

// Cuando sale una versión nueva del service worker, que se active de una vez
// en lugar de esperar a que se cierren todas las pestañas abiertas.
self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(self.clients.claim());
});

function esRecursoEstatico(url) {
  if (url.origin !== self.location.origin) return false;
  const ruta = url.pathname;
  // El HTML siempre se pide a la red para que un despliegue se vea ya.
  if (ruta === '/' || ruta === '/index.html') return false;
  if (ruta.endsWith('/main.dart.js')) return true;
  if (ruta.endsWith('/flutter_bootstrap.js')) return true;
  if (ruta.startsWith('/canvaskit/')) return true;
  if (ruta.startsWith('/assets/')) return true;
  if (ruta.startsWith('/icons/')) return true;
  if (ruta === '/manifest.json' || ruta === '/favicon.png') return true;
  return false;
}

self.addEventListener('fetch', (event) => {
  const peticion = event.request;
  if (peticion.method !== 'GET') return;

  let url;
  try {
    url = new URL(peticion.url);
  } catch (_) {
    return;
  }
  if (!esRecursoEstatico(url)) return;

  event.respondWith(
    caches.open(CACHE_ESTATICOS).then(async (cache) => {
      const guardado = await cache.match(peticion, { ignoreSearch: true });

      const irARed = fetch(peticion)
        .then((respuesta) => {
          if (respuesta && respuesta.ok) {
            cache.put(peticion, respuesta.clone()).catch(() => {});
          }
          return respuesta;
        })
        .catch(() => null);

      if (guardado) {
        // Se sirve desde caché y la actualización corre en segundo plano.
        event.waitUntil(irARed);
        return guardado;
      }

      const respuesta = await irARed;
      return respuesta ?? new Response('', { status: 504, statusText: 'Sin conexión' });
    }),
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const url = event.notification.data?.pedido_id
    ? `/#/pedido/${event.notification.data.pedido_id}`
    : '/';
  event.waitUntil(
    clients.matchAll({ type: 'window', includeUncontrolled: true }).then((windowClients) => {
      for (const client of windowClients) {
        if (client.url.includes(self.location.origin) && 'focus' in client) {
          return client.focus();
        }
      }
      return clients.openWindow(url);
    })
  );
});
