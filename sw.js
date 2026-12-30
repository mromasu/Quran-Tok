// Keeps a copy of the page's own files for when there is no connection. The newest version always comes from the network first.
const KEEP='playlist';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));
self.addEventListener('fetch',e=>{const r=e.request;if(r.method!='GET'||new URL(r.url).origin!=location.origin||r.headers.has('range'))return;
 e.respondWith(fetch(r).then(a=>{if(a.ok&&a.status==200){const b=a.clone();e.waitUntil(caches.open(KEEP).then(c=>c.put(r,b)).catch(()=>{}))}return a},async x=>await caches.match(r,{ignoreSearch:r.mode=='navigate'})||Promise.reject(x)))});
