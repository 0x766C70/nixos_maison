{ config
, pkgs
, ...
}:
{
  # msmtp is only invoked by root-run systemd units (backup-failure
  # notification, my_ip monitor in system/timers.nix), so the account
  # secret stays root-only.
  programs.msmtp = {
    enable = true;
    accounts.default = {
      auth = "on";
      # Submission port with STARTTLS, instead of the implicit port 25
      # (the msmtp default when no port is set).
      tls = "on";
      tls_starttls = "on";
      # Without a trust file msmtp does NOT verify the server
      # certificate: a man in the middle could capture the credentials.
      tls_trust_file = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      port = 587;
      host = "mail.infomaniak.com";
      from = "monitoring@766c70.com";
      user = "monitoring@766c70.com";
      passwordeval = "cat ${config.age.secrets.mail_infomaniak.path}";
    };
  };
}
