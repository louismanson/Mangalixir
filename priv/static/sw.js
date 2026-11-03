// Minimal service worker so browsers offer to install Mangalixir.
// Pages always come from the network; covers and pages already seen are
// served from the cache when offline.
const CACHE = "mangalixir-uploads-v1"

self.addEventListener("install", () => self.skipWaiting())
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()))

self.addEventListener("fetch", event => {
  const url = new URL(event.request.url)
  if (event.request.method !== "GET" || !url.pathname.startsWith("/uploads/")) return

  event.respondWith(
    caches.open(CACHE).then(async cache => {
      try {
        const response = await fetch(event.request)
        if (response.ok) cache.put(event.request, response.clone())
        return response
      } catch (error) {
        const cached = await cache.match(event.request)
        if (cached) return cached
        throw error
      }
    }),
  )
})
