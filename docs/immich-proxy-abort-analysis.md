# Mémo pour proxy-766c70 — avortements de streams h2 sur `pictures.766c70.com` (2026-12-25)

À destination de l'opérateur du reverse proxy (83.228.242.159 → tailnet 100.64.0.5 → maison).
Résumé d'une investigation menée côté maison ; le serveur applicatif est sain, le point
suspect est le chemin proxy.

## Symptôme constaté (côté utilisateur)

- App/PWA Immich sur Android : uploads OK, photos récentes OK, mais **impossible de
  remonter dans le temps** (vieux mois) **uniquement en data mobile**. En WiFi : OK.
- Contexte : upgrade immich serveur 2.7.5 → 3.4.2 (22/12 08:12) puis **4.0.1 le
  2026-12-22 21:30 CET** (web 4.0.1 précharge beaucoup plus de buckets d'un coup).

## Preuves côté maison (logs caddy, vhost pictures)

- **40 requêtes `GET /api/timeline/bucket?...` avortées** (`"status":0`, `size:0`,
  `duration` ~0.008–0.012 s, `resp_headers` = seul `Server: Caddy`) en rafale le
  **2026-12-24 22:42:36 → 22:42:40 CET**.
  - `remote_ip` = **100.64.0.5** (proxy-766c70), `proto` = HTTP/2.0 / h2,
    `remote_port` identique à celui des requêtes réussies précédentes (même connexion).
  - `X-Forwarded-For` = `<MOBILE_DATA_IP>` (92.184.x.x), UA =
    `Mozilla/5.0 (Android 17; Mobile; rv:162.0) Firefox/162.0` (PWA installée).
  - `timeBucket` = vieux mois (2013-12 … 2015-xx).
- **Contrôles (tout est OK)** :
  - Mêmes buckets en 200 avec contenu depuis l'IP WiFi (`<WIFI_IP>` = 109.222.x.x) et
    par intermittence depuis l'IP data : ex. `2017-03` → 200, 67 997 octets en 78 ms ;
    `2015-06` → 200, 9 660 octets en 14 ms. Le serveur répond en **< 100 ms** même pour
    2013.
  - Rafale de 10 requêtes parallèles via l'URL publique `https://pictures.766c70.com/api/timeline/bucket?...`
    depuis maison : 10× 401 en ~100 ms — le chemin proxy répond normalement.
  - 0 erreur côté `immich-server` sur 7 j ; 0 reindex postgres en cours.
  - **Avant l'upgrade 4.0.1** (avant 22/12 21:30) : l'IP data obtenait uniquement des
    200/304 sur le même endpoint, **0 status 0**. Après : 40 status 0 + 18×200 + 1×304.
- App native (`immich-android/4.0.1`) : n'appelle jamais `/api/timeline/*` via le proxy
  (0 en 7 j) ; 1 abort sur `/api/sync/stream` et 2 sur des thumbnails.

## Interprétation

`status:0` + `size:0` + durée ~10 ms = le stream h2 a été **reset avant le premier octet
de réponse**, côté appelant de la connexion proxy→maison (caddy ne répond pas, il constate
l'avortement). Le pattern (rafale de buckets lors d'un scroll rapide, lien data lent,
connexion h2 réutilisée) pointe vers un reset de streams côté **proxy-766c70**
(timeout lecture/idle, limite de streams concurrents, ou drop de la connexion tailnet
sous charge) — pas vers maison (caddy/immich répondent vite et bien dès que le stream
aboutit).

## Pistes à analyser sur proxy-766c70

1. Timeouts h2 sur le leg proxy→maison (tailnet) : `read_timeout`, `idle_timeout`,
   `write_timeout`, keepalive — un stream in-flight > N ms est-il reset ?
2. `max_concurrent_streams` / flow-control window h2 : la rafale de 40 streams les
   dépasse-t-elle ?
3. Buffering de réponse (`response_buffering`) sur le vhost pictures : un buffer trop
   petit pourrait reset les grosses réponses (les vieux buckets font 10–70 Ko+).
4. Le leg client→proxy (data mobile) : NAT/carrier qui coupe la connexion h2 au-delà
   de X s d'inactivité ou de Y streams — comparer avec le comportement en WiFi.
5. Optionnel : forcer HTTP/1.1 sur le vhost `pictures.766c70.com` côté proxy pour
   valider que le souci est spécifique à h2 (test A/B).

## Repro

Depuis un Android en data mobile (hors WiFi/tailnet) : ouvrir `https://pictures.766c70.com`,
se connecter, puis scroller rapidement la timeline vers 2013–2015. Observer côté maison :
`journalctl -u caddy -f | grep timeline/bucket` → rafale de `"status":0`.
En WiFi : mêmes buckets en 200/304.

## Notes

- IP clientes masquées dans ce mémo (`<MOBILE_DATA_IP>`, `<WIFI_IP>`) — repo public.
- Aucun secret dans les extraits (cookies/apikeys déjà redactés par caddy).
