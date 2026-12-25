# AGENTS.md — instructions permanentes pour l'agent (0x766C70)

## Communication différée avec l'opérateur

Si tu dois me transmettre une information **avec un décalage** (résultat d'une
surveillance programmée, contrôle à +1h, bilan, alerte hors session) et que
l'opérateur n'est pas présent pour te la lire en direct : **passe par mail**.

- Émetteur : `monitoring@766c70.com` (compte msmtp configuré dans
  `system/msmtp.nix`, secret agenix `mail_infomaniak`, lisible root uniquement)
- Destinataire : `vlp@fdn.fr`
- Mécanisme existant : `system/log-report.nix` (rapport hebdo analysé, lundi
  08:00, timer `log-report.timer`). Pour un envoi ponctuel : unit systemd
  oneshot tournant en root (seul root peut lire le secret msmtp — l'agent
  lui-même ne peut pas sudo).
