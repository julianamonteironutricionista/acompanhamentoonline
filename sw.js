/* Acompanhamento 3 meses - versão 2026.12.10-1511
   Guarda as duas apps no telemóvel para funcionarem sem internet. Quando há uma versão nova,
   fica à espera até a paciente tocar em "Atualizar agora". Os registos não estão aqui:
   estão na base de dados do navegador e não são tocados. */
const CACHE="acomp4m-2026.12.10-1511";
const FICHEIROS=["./","./index.html","./registos.html","./planeamento.html","./registos.webmanifest","./planeamento.webmanifest",
  "./registos-180.png","./registos-192.png","./registos-512.png","./planeamento-180.png","./planeamento-192.png","./planeamento-512.png","./registos-mask-512.png","./planeamento-mask-512.png","./lembrete.ics"];
/* a primeira versão (com pastas) servia o planeamento em todos os links: se ainda estiver no telemóvel, esta versão substitui-a logo */
self.addEventListener("install",e=>{e.waitUntil(caches.open(CACHE).then(c=>c.addAll(FICHEIROS.map(f=>new Request(f,{cache:"reload"})))).then(()=>caches.keys()).then(ks=>{if(ks.some(k=>/^(planeamento|registos)-/.test(k)))return self.skipWaiting()}))});
self.addEventListener("activate",e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==CACHE&&/^(acomp4m|planeamento|registos)-/.test(k)).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
self.addEventListener("message",e=>{if(e.data==="atualizar")self.skipWaiting()});
self.addEventListener("fetch",e=>{
  const r=e.request;if(r.method!=="GET"||new URL(r.url).origin!==location.origin)return;
  e.respondWith(caches.open(CACHE).then(c=>c.match(r,{ignoreSearch:true})).then(m=>m||fetch(r).catch(()=>caches.match("./index.html"))));
});
