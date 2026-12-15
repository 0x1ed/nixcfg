{
  flake.modules.nixos.naitoh =
    {
      pkgs,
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
          name = "vaultwarden/server";
          version = "testing";
        in
        {
          image = name + ":" + version;

          imageFile = pkgs.dockerTools.pullImage {
            imageName = name;
            imageDigest = "sha256:9974f93896e843fdb6cfaf8cf2f198621c9d02740792702f2cf49d556c8a4ce9";
            sha256 = "sha256-YYztB/4LocD8p58St0FwxNRb8qSjYLrJhkLIyuj52T8=";

            finalImageTag = version;
          };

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
