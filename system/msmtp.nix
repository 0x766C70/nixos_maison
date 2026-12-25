{ config
, pkgs
, ...
}:
{
  programs.msmtp = {
    enable = true;
    accounts.default = {
      auth = "on";
      tls = "on";
      tls_starttls = "on";
      tls_trust_file = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      port = 587;
      host = "mail.infomaniak.com";
      from = "monitoring@766c70.com";
      user = "monitoring@766c70.com";
      passwordeval = "cat ${config.age.secrets.mail_infomaniak.path}";
    };
  };
}
