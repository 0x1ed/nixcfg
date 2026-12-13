{
  flake.modules.nixos.boot =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {
      options.me =
        let
          inherit (lib) types mkEnableOption mkOption;
          cfg = config.me.boot;
        in
        {
          boot = {
            silent.enable = mkOption {
              type = types.bool;
              default = !cfg.debug.enable;
              description = "Enable silent boot";
            };
            debug.enable = mkEnableOption "Make boot verbose";
            encryption.enable = mkEnableOption "Make boot verbose";
            secureBoot.enable = mkEnableOption "Enable secure boot";
          };
        };

      config = lib.mkMerge [
        {
          persist.directories = [ "/var/lib/sbctl" ];

          boot.plymouth = {
            enable = true;

            # TODO: remove once upstream prompt cancellation fix is released
            package =
              (pkgs.plymouth.override {
                systemd = config.boot.initrd.systemd.package;
              }).overrideAttrs
                (old: {
                  patches = (old.patches or [ ]) ++ [
                    ./plymouth-cancel-prompts.patch
                  ];
                });

            theme = "spinner_alt";
            themePackages = [
              (pkgs.adi1090x-plymouth-themes.override {
                selected_themes = [ "spinner_alt" ];
              })
            ];
          };

          systemd.ctrlAltDelUnit = "poweroff.target";

          boot.kernel.sysctl."kernel.sysrq" = 1;

          systemd.settings.Manager.RebootWatchdogSec = "10s";

          boot.loader.limine = {
            enable = true;
            enableEditor = false;
            maxGenerations = 30;
            # TODO: watch nixpkgs issues about automating keys enrolling
            secureBoot.enable = config.me.boot.secureBoot.enable;
            style = {
              backdrop = "000000";
              wallpapers = lib.mkForce [ ];

              interface = {
                helpHidden = true;
                branding = "";
              };

              graphicalTerminal = {
                background = "FF000000";
                foreground = "FFFFFF";
              };
            };
            extraConfig = ''
              quiet: yes
            '';
          };
          boot.loader.timeout = 1;
        }
        (lib.mkIf config.me.boot.silent.enable {
          boot.kernelParams = [
            "quiet"
            "rd.systemd.show_status=false"
            "rd.udev.log_level=3"
            "udev.log_priority=3"
          ];

          boot.consoleLogLevel = lib.mkForce 0; # forcing because disko sets this
        })
        (lib.mkIf config.me.boot.debug.enable {
          boot.plymouth.enable = lib.mkForce false;

          boot.kernelParams = [
            "systemd.show_status=true"
            "systemd.log_level=debug"
            "systemd.log_target=kmsg"
            "log_buf_len=1M"
          ];
        })
        (lib.mkIf config.me.boot.encryption.enable (
          let
            inherit (config.boot.initrd.systemd) package;

            unlock = pkgs.writeShellScript "unlock-crypted" ''
              while read -r name device keyfile options; do
                [ "$name" = crypted ] && break
              done < /etc/crypttab

              [ "$name" = crypted ] || exit 1

              IFS=, read -ra opts <<< "$options"
              pass_opts=()

              for opt in "''${opts[@]}"; do
                case "$opt" in
                  fido2-*) ;;
                  *) pass_opts+=("$opt") ;;
                esac
              done

              pass_options=$(IFS=,; printf '%s' "''${pass_opts[*]}")

              fido_devices() {
                for dev in /dev/hidraw*; do
                  [ -c "$dev" ] || continue

                  case "$(${package}/bin/udevadm info -q property -n "$dev" 2>/dev/null)" in
                    *ID_FIDO_TOKEN=1*) echo "$dev" ;;
                  esac
                done
              }

              exec {events}< <(
                exec ${package}/bin/udevadm monitor \
                  --udev --subsystem-match=hidraw
              )

              monitor=$!
              trap 'kill "$monitor" 2>/dev/null || true' EXIT

              # wait until the udev monitor is ready
              while IFS= read -r -u "$events" line; do
                [ -z "$line" ] && break
              done

              # wait for initial device discovery
              ${package}/bin/udevadm settle --timeout=3 || true

              if [ -z "$(fido_devices)" ]; then
                while IFS= read -r -t 0.75 -u "$events" line; do
                  [ -n "$(fido_devices)" ] && break
                done
              fi

              while true; do
                devices=$(fido_devices)

                if [ -n "$devices" ]; then
                  plugins=1
                  active_options=$options
                else
                  plugins=0
                  active_options=$pass_options
                fi

                SYSTEMD_CRYPTSETUP_USE_TOKEN_MODULE=$plugins \
                  ${package}/bin/systemd-cryptsetup attach \
                  "$name" "$device" "$keyfile" "$active_options" &

                pid=$!

                # restart authentication when a security key is added or removed
                (
                  while IFS= read -r -u "$events" line; do
                    [ "$(fido_devices)" = "$devices" ] && continue
                    kill "$pid" 2>/dev/null || true
                    exit
                  done
                ) &

                watcher=$!

                wait "$pid"
                result=$?

                kill "$watcher" 2>/dev/null || true
                wait "$watcher" 2>/dev/null || true

                [ "$result" = 0 ] && exit 0

                # avoid busy looping on unexpected cryptsetup failures
                [ "$(fido_devices)" != "$devices" ] || sleep 1
              done
            '';
          in
          {
            boot.initrd.systemd = {
              storePaths = [ unlock ];

              # don't fail when a password is entered while the key isn't plugged in
              services."systemd-cryptsetup@crypted" = {
                overrideStrategy = "asDropin";

                serviceConfig = {
                  ExecStart = lib.mkForce [
                    ""
                    "${unlock}"
                  ];
                  TimeoutStartSec = "infinity";
                };
              };

              # prevent luks pw prompt from timing out
              settings.Manager.DefaultDeviceTimeoutSec = "infinity";
            };

            boot.initrd.luks.devices.crypted = {
              allowDiscards = true;
              crypttabExtraOpts = [
                "tpm2-device=auto"
                "fido2-device=auto"
                "token-timeout=2s"
                "tries=0"
              ];
            };
          }
        ))
      ];
    };
}
