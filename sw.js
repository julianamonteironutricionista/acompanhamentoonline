/* planeamento - versão 2026.12.02-2219
   Guarda a app no telemóvel para funcionar sem internet. Quando há uma versão nova,
   fica à espera até a paciente tocar em "Atualizar agora". Os registos não estão aqui:
   estão na base de dados do navegador e não são tocados. */
const CACHE="planeamento-2026.12.02-2219";
const FICHEIROS=["./","./index.html","./manifest.webmanifest","./icone-180.png","./icone-192.png","./icone-512.png"];
self.addEventListener("install",e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(FICHEIROS.map(f=>new Request(f,{cache:"reload"})))))});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k.startsWith("planeamento-")&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
self.addEventListener("message",e=>{if(e.data==="atualizar")self.skipWaiting()});
self.addEventListener("fetch",e=>{
  const r=e.request;if(r.method!=="GET"||new URL(r.url).origin!==location.origin)return;
  if(r.mode==="navigate"){e.respondWith(caches.match("./index.html").then(c=>c||fetch(r)));return}
  e.respondWith(caches.match(r,{ignoreSearch:true}).then(c=>c||fetch(r)));
});
