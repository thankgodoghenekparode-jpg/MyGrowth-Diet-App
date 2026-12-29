/* This worker has a dedicated /push/ scope and does not replace Flutter's worker. */
self.addEventListener('push', (event) => {
  event.waitUntil((async () => {
    let payload = {};
    try {
      payload = event.data ? event.data.json() : {};
    } catch (_) {
      payload = { body: event.data?.text() || '' };
    }
    const title = payload.title || 'MyGrowth reminder';
    await self.registration.showNotification(title, {
      body: payload.body || 'It is time for your daily growth activities.',
      icon: new URL('/icons/Icon-192.png', self.location.origin).href,
      badge: new URL('/icons/Icon-192.png', self.location.origin).href,
      tag: payload.tag || 'mygrowth-reminder',
      renotify: false,
      data: payload.data || {},
    });
  })());
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const route = event.notification.data?.link || '/notifications';
  const target = new URL('/', self.location.origin);
  target.hash = route.startsWith('/') ? route : `/${route}`;
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const appWindow = windows.find((client) => new URL(client.url).origin === target.origin);
    if (appWindow) {
      await appWindow.navigate(target.href);
      return appWindow.focus();
    }
    return self.clients.openWindow(target.href);
  })());
});
