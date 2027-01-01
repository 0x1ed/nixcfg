{
  hosts = [ "naitoh" ];

  nixos =
    {
      config,
      ...
    }:
    let
      inherit (config.me.services.vaultwarden) port;
    in
    {
      me.services.vaultwarden = {
        subdomain = "vault";
        port = 11014;
      };

      systemd.tmpfiles.settings.vaultwarden."/data/main/.state/vaultwarden".d = {
        group = "root";
        user = "root";
        mode = "0700";
      };

      virtualisation.oci-containers.containers.vaultwarden =
        let
          name = "docker.io/vaultwarden/server";
          version = "latest";
        in
        {
          image = name + ":" + version;
          pull = "always";

          ports = [
            "127.0.0.1:${toString port}:80"
          ];

          volumes = [
            "/data/main/.state/vaultwarden:/data"
          ];

          environment = {
            DOMAIN = config.me.services.vaultwarden.url;
            SIGNUPS_ALLOWED = "false";
          };
        };
    };
}
