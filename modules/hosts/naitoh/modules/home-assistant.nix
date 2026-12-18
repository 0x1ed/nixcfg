{
  flake.modules.nixos.naitoh =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      stateDir = "/data/main/.state/home-assistant";

      configuration =
        pkgs.writeText "configuration.yaml"
          # yaml
          ''
            default_config:

            homeassistant:
              name: Home
              time_zone: ${config.time.timeZone}
              unit_system: metric
              currency: EUR
              country: FR

            automation: !include automations.yaml
            script: !include scripts.yaml
            scene: !include scenes.yaml

            shell_command:
              wake_cutler: >-
                ssh -i /config/.ssh/wake_cutler
                -o BatchMode=yes
                -o StrictHostKeyChecking=yes
                -o UserKnownHostsFile=/config/.ssh/known_hosts
                ayko@192.168.1.157
                'sudo -n etherwake -i eth0 10:ff:e0:e4:d6:82'

            recorder:
              purge_keep_days: 7

            auth_oidc:
              client_id: "04db64b6-3287-4dcb-89e7-cf48826c67b2"
              discovery_url: "https://id.0xaa.me/.well-known/openid-configuration"
              display_name: "Pocket ID"
              roles:
                admin: "admins"
              features:
                default_redirect: true
          '';
    in
    {
      me.services.home-assistant = {
        subdomain = "ha";
        port = 8123;
      };

      systemd.tmpfiles.settings.home-assistant = {
        "${stateDir}".d = {
          group = "root";
          user = "root";
          mode = "0700";
        };

        "${stateDir}/automations.yaml".f.argument = "[]";
        "${stateDir}/scripts.yaml".f.argument = "{}";
        "${stateDir}/scenes.yaml".f.argument = "[]";
      };

      virtualisation.oci-containers.containers.home-assistant =
        let
          name = "ghcr.io/home-assistant/home-assistant";
          version = "2026.12.0";
        in
        {
          image = name + ":" + version;

          imageFile = pkgs.dockerTools.pullImage {
            imageName = name;
            imageDigest = "sha256:03c0f60f78b6957be16883a996aca11ba3b8bb9cdde4110e6f926a85cdcb2c6d";
            sha256 = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";

            finalImageTag = version;
          };

          extraOptions = [
            "--network=host"
            "--cap-add=NET_ADMIN"
            "--cap-add=NET_RAW"
          ];

          volumes = [
            "${stateDir}:/config"
            "${configuration}:/config/configuration.yaml:ro"
            "/run/dbus:/run/dbus:ro"
          ];

          environment.TZ = config.time.timeZone;
        };
    };
}
