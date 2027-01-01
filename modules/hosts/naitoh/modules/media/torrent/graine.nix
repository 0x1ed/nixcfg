{
  hosts = [ "naitoh" ];

  nixos =
    { config, pkgs, ... }:
    {
      me.services.graine = {
        subdomain = "graine";
        port = 3000;
      };

      me.hostSecrets."oidc/graine" = { };
      me.hostSecrets."autobrr/api_key" = { };

      virtualisation.oci-containers.containers.graine =
        let
          name = "ghcr.io/0x1ed/graine";
          version = "latest";
        in
        {
          image = name + ":" + version;
          pull = "always";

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

                auth = {
                  enabled = true;
                  cookie_secure = true;
                  mode = "oidc";

                  oidc = {
                    issuer_url = config.me.services.pocket-id.url;
                    client_id = "fc621c86-262d-46fc-90ea-15cbd05e0f75";
                    client_secret_file = "/run/secrets/graine-oidc-client-secret";
                    redirect_url = "${config.me.services.graine.url}/auth/oidc/callback";
                    auto_redirect = true;
                    allowed_subjects = [ config.me.oidcSubject ];
                  };
                };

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
              "${config.sops.secrets."oidc/graine".path}:/run/secrets/graine-oidc-client-secret:ro"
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
