{{flutter_js}}
{{flutter_build_config}}

async function prepareOffline() {
  if (!('serviceWorker' in navigator)) return;
  const workers = navigator.serviceWorker;
  if (workers.controller?.scriptURL.endsWith('/offline-sw.js')) return;
  await workers.register('offline-sw.js');
  if (workers.controller?.scriptURL.endsWith('/offline-sw.js')) return;

  await new Promise((resolve) => {
    const changed = () => {
      if (!workers.controller?.scriptURL.endsWith('/offline-sw.js')) return;
      workers.removeEventListener('controllerchange', changed);
      resolve();
    };
    workers.addEventListener('controllerchange', changed);
    setTimeout(() => {
      workers.removeEventListener('controllerchange', changed);
      resolve();
    }, 2500);
    changed();
  });
}

Promise.race([
  prepareOffline().catch(() => {}),
  new Promise((resolve) => setTimeout(resolve, 2500)),
]).then(() => _flutter.loader.load({
  config: {canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href},
}));
