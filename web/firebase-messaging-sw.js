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
