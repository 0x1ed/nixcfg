[
  {
    tag = "desktop";

    nixos =
      {
        pkgs,
        lib,
        config,
        ...
      }:
      {
        nixpkgs.overlays = [
          (_final: prev: {
            librepods = prev.librepods.overrideAttrs (old: {
              patches = (old.patches or [ ]) ++ [
                ./librepods-noise-toggle.patch
              ];
            });
          })
        ];

        me.desktop.bindings."Mod+Shift+N" = "${lib.getExe' pkgs.librepods "librepods-ctl"} noise:toggle";

        persist.directories = [ "/var/lib/bluetooth" ];

        packages = [ pkgs.adw-bluetooth ];

        programs.librepods.enable = true;
        users.users.${config.me.user}.extraGroups = [ "librepods" ];

        systemd.user.services.librepods = {
          description = "LibrePods";

          wantedBy = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];

          serviceConfig = {
            ExecStart = "/run/wrappers/bin/librepods --hide";
            Restart = "on-failure";
            RestartSec = 3;
          };
        };

        hardware.bluetooth = {
          enable = true;
          settings = {
            General = {
              ControllerMode = "bredr";
              MultiProfile = "multiple";
              Privacy = "device";
              FastConnectable = true;
            };
          };
        };
      };
  }
  {
    hosts = [ "woz" ];

    nixos = { pkgs, ... }: {
      # from: https://github.com/christian-korneck/asahi-bt-a2dp-fix
      # related to: https://github.com/bluez/bluez/issues/1976
      systemd.services.bt-a2dp-fix = {
        description = "Bluetooth A2DP stutter fix for Apple Silicon BCM4378";
        after = [ "bluetooth.target" ];
        wants = [ "bluetooth.target" ];
        wantedBy = [ "multi-user.target" ];

        path = [
          pkgs.bluez
          pkgs.expect # unbuffer is from expect
        ];

        serviceConfig = {
          Type = "simple";
          Restart = "always";
          RestartSec = 5;
          ExecStart = pkgs.writeShellScript "bt-a2dp-fix" ''
            unbuffer bluetoothctl --monitor | while read -r line; do
              if [[ "$line" =~ Device.*([0-9A-F:]{17}).*Connected:\ yes ]]; then
                mac="''${BASH_REMATCH[1]}"
                sleep 2
                bluetoothctl info "$mac" | grep -q "Audio Sink" || continue
                handle=$(hcitool con | grep -i "$mac" | grep -oP 'handle \K[0-9]+')
                [[ -n "$handle" ]] && hcitool cmd 0x3f 0x57 "$(printf 0x%02X $handle)" 0x00 0x01
              fi
            done
          '';
        };
      };

      services.pipewire.wireplumber.extraConfig = {
        "51-bluetooth-no-mic" = {
          "monitor.bluez.properties" = {
            "bluez5.roles" = [
              "a2dp_sink"
              "a2dp_source"
            ];
          };
        };
        "50-bt-latency" = {
          "monitor.bluez.rules" = [
            {
              matches = [ { "node.name" = "~bluez_output.*"; } ];
              actions.update-props = {
                "latency.internal.ns" = 100000000;
              };
            }
          ];
        };
      };
    };
  }
]
