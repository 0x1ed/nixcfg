{
  flake.modules.nixos.naitoh =
    {
      pkgs,
      config,
      ...
    }:
    {
      me.services.cleanuparr = {
        subdomain = "cleanup";
        port = 11011;
      };

      systemd.tmpfiles.settings.cleanuparr."/data/main/.state/cleanuparr".d = {
        group = "root";
        user = "root";
        mode = "0755";
      };

      virtualisation.oci-containers.containers.cleanuparr =
        let
          name = "ghcr.io/cleanuparr/cleanuparr";
          version = "latest";
        in
        {
          image = name + ":" + version;
          pull = "always";

          extraOptions = [ "--network=host" ];

          volumes = [
            "/data/main/.state/cleanuparr/:/config"
          ];

          environment = {
            TZ = toString config.time.timeZone;
            PUID = "0";
            PGID = "0";
            BIND_ADDRESS = "127.0.0.1";
          };
        };
    };
}
