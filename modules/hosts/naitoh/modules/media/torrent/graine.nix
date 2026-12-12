{
  flake.modules.nixos.naitoh =
    { config, pkgs, ... }:
    {
      me.services.graine = {
        subdomain = "graine";
        port = 3000;
        sso = true;
      };

      me.hostSecrets."autobrr/api_key" = { };

      virtualisation.oci-containers.containers.graine =
        let
          name = "ghcr.io/0x7375/graine";
          version = "latest";
        in
        {
          image = name + ":" + version;

          imageFile = pkgs.dockerTools.pullImage {
            imageName = name;
            imageDigest = "sha256:bcb940a1e4cf6fb64bbaecef01ffea99ba00a03fedfcf50100a035dbe2026d76";
            sha256 = "sha256-4kFfJ0kYTRhC2NBga1zw1YEBzAvk6RDEVm5y3s4SjDw=";

            finalImageTag = version;
          };

          extraOptions = [ "--network=host" ];

          volumes =
            let
              graineConfig = (pkgs.formats.toml { }).generate "graine.toml" {
                qbittorrent = {
                  username = "admin";
                  password_file = "/run/secrets/qbittorrent-pw";
                  address = "http://127.0.0.1:${toString config.nixflix.torrentClients.qbittorrent.webuiPort}";
                };

                autobrr = {
                  address = "http://127.0.0.1:${toString config.services.autobrr.settings.port}";
                  api_key_file = "/run/secrets/autobrr-api-key";
                };
                sonarr = {
                  address = "http://127.0.0.1:${toString config.nixflix.sonarr.config.hostConfig.port}";
                  api_key_file = "/run/secrets/sonarr-api-key";
                };
                radarr = {
                  address = "http://127.0.0.1:${toString config.nixflix.radarr.config.hostConfig.port}";
                  api_key_file = "/run/secrets/radarr-api-key";
                };

                hide_public_trackers = true;

                disk_path = "/data/shared";
                high_watermark = 0.85;
                low_watermark = 0.82;

                listen = "127.0.0.1:3000";
                web_dir = "/opt/graine/web";

                managed_categories = [
                  "autobrr"
                  "sonarr"
                  "radarr"
                ];

                trackers = [
                  {
                    name = "DIGITALCORE";
                    hosts = [
                      "tracker.digitalcore.club"
                      "trackerprxy.digitalcore.club"
                    ];
                  }
                  {
                    name = "V3X";
                    hosts = [
                      "tk.v3x.tw"
                      "announce.v3x.club"
                    ];
                  }
                  {
                    name = "C411";
                    hosts = [
                      "c411.org"
                      "tk.c411.tw"
                    ];
                  }
                  {
                    name = "TR4KER";
                    hosts = [ "tk.tr4ker.net" ];
                  }
                  {
                    name = "SPEEDAPP";
                    hosts = [
                      "ramjet.speedapp.io"
                      "ramjet.speedapp.to"
                      "ramjet.speedappio.org"
                    ];
                  }
                  {
                    name = "SEEDCORE";
                    hosts = [ "seedcore.net" ];
                  }
                ];
              };
            in
            [
              "${graineConfig}:/etc/graine/config.toml:ro"
              "${config.sops.secrets."qbittorrent/pw".path}:/run/secrets/qbittorrent-pw:ro"
              "${config.sops.secrets."sonarr/api_key".path}:/run/secrets/sonarr-api-key:ro"
              "${config.sops.secrets."radarr/api_key".path}:/run/secrets/radarr-api-key:ro"
              "${config.sops.secrets."autobrr/api_key".path}:/run/secrets/autobrr-api-key:ro"
              "/var/lib/graine:/var/lib/graine"
              "/data/shared:/data/shared:ro"
            ];
        };

      systemd.tmpfiles.rules = [
        "d /var/lib/graine 0700 root root - -"
      ];

      persist.directories = [
        "/var/lib/graine"
      ];
    };
}
