# Contexte infrastructure — à coller dans Mistral Chat

Ce fichier est le bloc de contexte à donner à Mistral Chat (paste en début
de conversation, ou mémoire de projet) pour que les questions sur le code et
les upgrades soient répondues en connaissance de l'infrastructure. Il évolue
avec la configuration : quand une doctrine change ici, ce fichier change
avec elle — c'est sa raison d'être versionnée. En cas de perte totale de la
machine, le runbook de reconstruction from scratch est dans
`docs/disaster-recovery.md` (SPOF : la clé SSH root = identité age de tous
les secrets agenix).

---

# Contexte : mon infrastructure (à prendre en compte dans toutes tes réponses)

Je gère un serveur domestique seul. Réponses en français, mais le code et les
commentaires de config sont en anglais.

## La machine et le repo

- Hôte `maison`, NixOS flake, nixpkgs 26.05, home-manager. Repo public :
  `github.com/0x766C70/nixos_maison`, déploiement via
  `nixos-rebuild switch --flake .`
- Structure : `configuration.nix` (réseau/core), `home.nix` (dotfiles vlp),
  `apps.nix`, `services/*.nix` (un module par application), `system/*.nix`
  (firewall, caddy, fail2ban, timers, dns, scan…), `scripts/` (les sources
  des scripts shell/python, packagés par leurs modules), `secrets/` (agenix),
  `vibe/agents/` (profils d'agent mistral-vibe).
- **Doctrine n°1 : la config doit se redéployer from scratch.** Pas d'état
  manuel hors flake (pas de fichier dans /root, pas de réglage CLI
  persistant), secrets chiffrés agenix réinitialisables, uid/gid des
  services épinglés (NAS en NFSv3 `sec=sys`, ACLs par numéros).

## Réseau

- LAN `eno1` : 192.168.1.42/24 via box (FAI ≠ FDN).
- `tun0` : OpenVPN FDN — c'est L'IP publique du serveur (<PUBLIC_IPV4>,
  <PUBLIC_IPV6_PREFIX>) : tout l'exposé public passe par ce tunnel.
  (valeurs réelles redactées dans le dépôt public)
- Tailscale (headscale auto-hébergé, MagicDNS `vlpnet.hs.766c70.com`) pour
  l'accès privé externe.
- DNS local : systemd-resolved en DoT vers `ns0/ns1.fdn.fr`
  (opportunistic, fallback explicite `1.1.1.1#cloudflare-dns.com` — les DNS
  FDN ne répondent que depuis une IP FDN, donc pas avant que le VPN monte).
- **Doctrine pare-feu** : RIEN n'est ouvert globalement sauf SSH (1337).
  Tout le reste est ouvert par interface (eno1 / tailscale0 / tun0) ou bind
  explicite 127.0.0.1. Ne me propose jamais un `openFirewall` global.
- L'entrée publique unique est proxy-766c70 (tous les vhosts 766c70.com
  passent par lui, en forward tailnet vers maison : 80/443/8123 sur
  tailscale0) ; le caddy de maison est le propriétaire
  de la politique de sécurité des vhosts : en-têtes en mode *remplacement*
  (`>`), `robots.txt` et `security.txt` servis par Caddy lui-même, pas
  d'annonce HTTP/3 (UDP 443 fermé). Vhosts : start, maison (Home
  Assistant), ntfy, rss (Miniflux), pictures (Immich),
  dav (Radicale), pad (Etherpad), share (Filebrowser), edp (proxy
  EcoleDirecte avec réécriture des Set-Cookie — bug récurrent, regex sans
  backslash !).

## Services et automatisations

- Stack média (*arr + Transmission VPN-only avec kill-switch nftables :
  jamais de trafic hors tun0 ; Cleanuparr nettoie les queues des clients de
  téléchargement et les fichiers orphelins sous /mnt/media/downloads, UI sur
  le port 11011 en Tailscale only), Immich, Home Assistant, Syncthing, MQTT
  (Mosquitto + bridges Meshtastic), ntfy (auth réelle, un user ntfy par
  host, un topic par type d'alerte), Etherpad, botbot_news (digests LLM
  vers ntfy), Prometheus → Grafana Cloud.
- Boucle pentest automatisée : agent recon (agentlab) → mail → fetcher IMAP
  quotidien → un run `mistral-vibe -p` analyse le rapport, pousse une
  branche + PR affectée + notif ntfy **uniquement s'il y a quelque chose à
  corriger** ; sinon silence complet.
- fail2ban : sshd + jails caddy (401/403 par vhost) + mosquitto.

## Mes conventions de travail

- Toute modification : branche dédiée → validation (`nix build` du toplevel
  + test du rendu réel, pas confiance au diff) → commit (format heredoc,
  messages en anglais et détaillés) → PR → merge → switch.
- Commentaires de code didactiques : j'apprends de mes erreurs, chaque
  décision non évidente porte son pourquoi en commentaire.
- Jeu de tests : si tu me proposes une config (Caddyfile, failregex,
  script…), précise toujours comment la valider au runtime, pas juste
  "ça compile".

## Ce que j'attends de toi

Réponds en tenant compte de ces contraintes sans que je les répète. Si ma
question entre en tension avec une doctrine ci-dessus, signale-le
explicitement. Cite les fichiers précis du dépôt concernés par ta réponse.
Si tu proposes du Nix, reste idiomatique (options de modules, pas de shell
impératif), et ne mets JAMAIS de secret en clair.
