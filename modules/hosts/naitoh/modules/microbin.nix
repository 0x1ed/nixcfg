{
  flake.modules.nixos.naitoh =
    {
      pkgs,
      config,
      ...
    }:
    let
      inherit (config.me.services.microbin) port;
      stateDir = "/var/lib/microbin-container";
      persistDir = "/persist${stateDir}";
      persistParentDir = builtins.dirOf persistDir;
      migrationDir = "${persistDir}.pre-subvolume";
      mountUnit = "var-lib-microbin\\x2dcontainer.mount";
      dataDir = "${stateDir}/data";
      btrfs = "${pkgs.btrfs-progs}/bin/btrfs";
    in
    {
      me.services.microbin = {
        subdomain = "share";
        port = 8099;
      };

      persist.directories = [
        {
          directory = stateDir;
          user = "microbin";
          group = "microbin";
          mode = "0700";
        }
      ];

      users.groups.microbin = { };
      users.users.microbin = {
        isSystemUser = true;
        group = "microbin";
        home = stateDir;
        createHome = false;
        linger = true;
        autoSubUidGidRange = true;
      };

      me.hostSecrets.cloudflared_microbin = { };
      sops.secrets.microbin_pw = { };
      sops.templates."microbin.env" = {
        owner = "microbin";
        content = ''
          MICROBIN_ADMIN_USERNAME=admin
          MICROBIN_ADMIN_PASSWORD=${config.sops.placeholder.microbin_pw}
          MICROBIN_UPLOADER_PASSWORD=${config.sops.placeholder.microbin_pw}
        '';
      };

      services.cloudflared = {
        enable = true;

        tunnels."5fb55271-3fae-4701-a311-522b5417f883" = {
          credentialsFile = config.sops.secrets.cloudflared_microbin.path;

          ingress."share.0xaa.me" = "http://127.0.0.1:${toString config.me.services.microbin.port}";

          default = "http_status:404";
        };
      };

      virtualisation.oci-containers.containers.microbin =
        let
          name = "docker.io/danielszabo99/microbin";
          version = "latest";
        in
        {
          image = name + ":" + version;
          pull = "always";

          podman.user = "microbin";

          ports = [ "127.0.0.1:${toString port}:8080" ];
          volumes = [ "${dataDir}:/app/microbin_data:U" ];
          environmentFiles = [ config.sops.templates."microbin.env".path ];

          environment = {
            MICROBIN_BIND = "0.0.0.0";
            MICROBIN_PORT = "8080";
            MICROBIN_PUBLIC_PATH = "https://share.0xaa.me";

            MICROBIN_HIDE_HEADER = "true";
            MICROBIN_NO_LISTING = "true";
            MICROBIN_READONLY = "true";
            MICROBIN_EDITABLE = "false";

            MICROBIN_PRIVATE = "false";
            MICROBIN_ENABLE_READONLY = "false";

            MICROBIN_ETERNAL_PASTA = "true";
            MICROBIN_DEFAULT_EXPIRY = "never";
            MICROBIN_MAX_EXPIRY = "never";
            MICROBIN_GC_DAYS = "0";

            MICROBIN_ENABLE_BURN_AFTER = "true";
            MICROBIN_DEFAULT_BURN_AFTER = "0";

            MICROBIN_MAX_FILE_SIZE_UNENCRYPTED_MB = "100";
            MICROBIN_DISABLE_TELEMETRY = "true";
            MICROBIN_DISABLE_UPDATE_CHECKING = "true";

            MICROBIN_ENCRYPTION_CLIENT_SIDE = "false";
            MICROBIN_ENCRYPTION_SERVER_SIDE = "false";
          };

          extraOptions = [
            "--network=microbin-internal"
            "--read-only"
            "--cap-drop=ALL"
            "--security-opt=no-new-privileges"
            "--pids-limit=128"
            "--tmpfs=/tmp:rw,nosuid,nodev,size=128m"
          ];
        };

      # Hard 5 GiB limit, including rootless Podman storage.
      systemd.services.microbin-quota = {
        description = "MicroBin Btrfs quota";

        requiredBy = [ mountUnit ];
        before = [ mountUnit ];

        unitConfig = {
          DefaultDependencies = false;
          RequiresMountsFor = "/persist";
        };

        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };

        script = ''
          set -euo pipefail

          install -d -m 0755 "${persistParentDir}"

          # Preservation may have created an ordinary directory here. Move it
          # aside so the quota can be applied to a dedicated Btrfs subvolume.
          if ! ${btrfs} subvolume show "${persistDir}" >/dev/null 2>&1; then
            if [[ -e "${persistDir}" || -L "${persistDir}" ]]; then
              if [[ -L "${persistDir}" || ! -d "${persistDir}" ]]; then
                echo "Refusing to replace non-directory ${persistDir}" >&2
                exit 1
              fi

              if [[ -e "${migrationDir}" || -L "${migrationDir}" ]]; then
                # A previous attempt may have moved the original directory
                # before creating the subvolume. Only remove a fresh, empty
                # directory recreated by tmpfiles; never discard user data.
                rmdir -- "${persistDir}" || {
                  echo "Both ${persistDir} and migration directory ${migrationDir} exist; refusing to overwrite data" >&2
                  exit 1
                }
              else
                mv -- "${persistDir}" "${migrationDir}"
              fi
            fi

            ${btrfs} subvolume create "${persistDir}"
          fi

          # Resume an interrupted migration safely. cp is repeatable, and the
          # original is removed only after a successful copy.
          if [[ -e "${migrationDir}" || -L "${migrationDir}" ]]; then
            if [[ -L "${migrationDir}" || ! -d "${migrationDir}" ]]; then
              echo "Migration source ${migrationDir} is not a directory" >&2
              exit 1
            fi

            cp -a --reflink=never "${migrationDir}/." "${persistDir}/"
            rm -rf -- "${migrationDir}"
          fi

          chown microbin:microbin "${persistDir}"
          chmod 0700 "${persistDir}"

          if ! ${btrfs} quota status --is-enabled /persist; then
            ${btrfs} quota enable --simple /persist
          fi

          ${btrfs} qgroup limit 5G "${persistDir}"
        '';
      };

      systemd.services.podman-microbin = {
        requires = [ mountUnit ];
        after = [ mountUnit ];

        serviceConfig.ExecStartPost = "${config.virtualisation.podman.package}/bin/podman image prune --all --force";

        preStart = ''
          install -d -m 0700 "${dataDir}"

          ${pkgs.podman}/bin/podman network exists microbin-internal ||
            ${pkgs.podman}/bin/podman network create \
              --internal --disable-dns microbin-internal
        '';
      };
    };
}
