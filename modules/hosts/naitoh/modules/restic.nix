{
  hosts = [ "naitoh" ];

  nixos =
    {
      config,
      lib,
      mv,
      pkgs,
      ...
    }:
    let
      usbBackups = [
        "syncthing"
        "services"
        "git"
      ];

      remotes = {
        local = {
          time = "18:00:00";
          path = "/data/main/backups/restic/";
        };

        backblaze = {
          time = "22:00:00";
          path = "rclone:backblaze:restic9678412/";
        };

        usb = {
          time = null;
          path = "/mnt/restic-usb/restic/";
        };
      };

      backrestRepo = remote: name: {
        id = "${remote}-${name}";
        uri = remotes.${remote}.path + name;
        password = "\${file:\${CREDENTIALS_DIRECTORY}/restic-pw}";
        autoInitialize = false;

        forgetPolicy.schedule.disabled = true;
        prunePolicy.schedule.disabled = true;
        checkPolicy.schedule.disabled = true;
      };

      backrestConfig = pkgs.writeText "backrest-config.json" (
        builtins.toJSON {
          instance = config.networking.hostName;

          auth.disabled = true;

          repos =
            map (backrestRepo "local") usbBackups
            ++ map (backrestRepo "backblaze") usbBackups
            ++ map (backrestRepo "usb") usbBackups;
        }
      );
    in
    {
      packages = with pkgs; [
        rclone
        restic
        backrest
      ];

      me.hostSecrets."restic_pw" = { };

      me.hostSecrets."backblaze/account" = { };
      me.hostSecrets."backblaze/key" = { };

      sops.templates."rclone.ini".content =
        # ini
        ''
          [backblaze]
          type        = b2
          account     = ${config.sops.placeholder."backblaze/account"}
          key         = ${config.sops.placeholder."backblaze/key"}
          hard_delete = true
        '';

      vars.RESTIC_PASSWORD_FILE = config.sops.secrets."restic_pw".path;

      services.restic.backups =
        let
          backupConfig =
            {
              remote,
              day,
              paths,
              name,
              exclude,
            }:
            let
              preparedPath = "/run/restic-backups-${remote}-${name}/prepared";
              vaultwardenSnapshot = "${preparedPath}/vaultwarden/db.sqlite3";
            in
            {
              initialize = true;
              passwordFile = config.sops.secrets."restic_pw".path;
              rcloneConfigFile = config.sops.templates."rclone.ini".path;

              repository = remotes.${remote}.path + name;

              paths = paths ++ lib.optional (name == "services") preparedPath;

              exclude =
                exclude
                ++ lib.optionals (name == "services") [
                  "/data/main/.state/vaultwarden/db.sqlite3"
                  "/data/main/.state/vaultwarden/db.sqlite3-wal"
                  "/data/main/.state/vaultwarden/db.sqlite3-shm"
                  "/data/main/.state/vaultwarden/db.sqlite3-journal"
                ];

              backupPrepareCommand =
                if name == "services" then
                  # bash
                  ''
                    set -euo pipefail
                    umask 077

                    ${pkgs.coreutils}/bin/mkdir -p \
                      ${lib.escapeShellArg "${preparedPath}/vaultwarden"}

                    ${pkgs.sqlite}/bin/sqlite3 \
                      /data/main/.state/vaultwarden/db.sqlite3 \
                      "VACUUM INTO '${vaultwardenSnapshot}';"

                    test "$(${pkgs.sqlite}/bin/sqlite3 \
                      ${lib.escapeShellArg vaultwardenSnapshot} \
                      'PRAGMA quick_check;')" = "ok"
                  ''
                else
                  null;

              pruneOpts = [
                "--keep-weekly 4"
                "--keep-monthly 6"
              ];

              timerConfig =
                if remotes.${remote}.time == null then
                  null
                else
                  {
                    OnCalendar = day + " *-*-* " + remotes.${remote}.time;
                    Persistent = true;
                  };

              rcloneOptions = {
                "fast-list" = "true";
                "transfers" = "50";
              };
            };

          createBackups =
            name:
            {
              paths,
              day,
              exclude ? [ ],
            }:
            builtins.listToAttrs (
              map
                (remote: {
                  name = "${remote}-${name}";
                  value = backupConfig {
                    inherit
                      remote
                      day
                      paths
                      name
                      exclude
                      ;
                  };
                })
                [
                  "local"
                  "backblaze"
                  "usb"
                ]
            );
        in
        (createBackups "syncthing" {
          paths = [ "/data/main/syncthing" ];
          day = "Sat";
          exclude = [
            ".stfolder"
            ".stversions"
            ".stignore"
          ];
        })
        // (createBackups "services" {
          paths = [
            "/data/main/.state"
            "/var/lib/radicale"
            "/var/lib/microbin-container"
            "/var/lib/graine"
            "/var/lib/pocket-id"
            "/var/lib/qui"
            "/var/lib/rayfish"
            "/var/lib/passkey-inventory"
            "/var/lib/private/autobrr"
            "/var/lib/private/beszel-agent"
            "/var/lib/private/beszel-hub"
          ];
          day = "Sun";
        })
        // (createBackups "git" {
          paths = [ "/data/main/backups/git" ];
          day = "Mon";
        });

      me.services.restic = {
        subdomain = "restic";
        port = 9898;
        sso = true;
      };

      persist.directories = [ "/var/lib/backrest" ];

      systemd.services = {
        restic-usb-backup = {
          description = "Run all Restic backups to the USB disk";

          serviceConfig.Type = "oneshot";

          script =
            let
              systemctl = lib.getExe' pkgs.systemd "systemctl";
            in
            # bash
            ''
              set -euo pipefail

              if ${lib.getExe' pkgs.util-linux "mountpoint"} -q /mnt/restic-usb; then
                echo "/mnt/restic-usb is already mounted; refusing to run." >&2
                exit 1
              fi

              mkdir -p /mnt/restic-usb
              ${lib.getExe' pkgs.util-linux "mount"} /mnt/restic-usb
              trap '${lib.getExe' pkgs.util-linux "umount"} /mnt/restic-usb' EXIT

              ${systemctl} start restic-backups-usb-syncthing.service
              ${systemctl} start restic-backups-usb-services.service
              ${systemctl} start restic-backups-usb-git.service
            '';
        };

        backrest = {
          description = "Backrest";
          wantedBy = [ "multi-user.target" ];
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          path = with pkgs; [
            restic
            rclone
          ];

          environment = {
            BACKREST_PORT = "127.0.0.1:9898";
            BACKREST_DATA = "/var/lib/backrest";
            BACKREST_CONFIG = "/var/lib/backrest/config.json";
            BACKREST_EXTERNAL_CONFIG = "${backrestConfig}";
            BACKREST_RESTIC_COMMAND = lib.getExe pkgs.restic;
            RCLONE_CONFIG = config.sops.templates."rclone.ini".path;
          };

          serviceConfig = {
            User = "root";
            Group = "root";
            StateDirectory = "backrest";
            StateDirectoryMode = "0700";
            ExecStart = lib.getExe mv.latest.backrest;
            Restart = "on-failure";
            RestartSec = 5;

            LoadCredential = [
              "restic-pw:${config.sops.secrets."restic_pw".path}"
            ];
          };
        };
      };
    };
}
