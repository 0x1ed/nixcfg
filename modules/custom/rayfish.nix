{
  flake.modules.nixos.custom =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.services.rayfish;
      ray = "${lib.getBin cfg.package}/bin/ray";

      postStart = pkgs.writeShellScript "rayfish-post-start" ''
        set -eu

        attempt=0
        while [ "$attempt" -lt 30 ]; do
          if ${ray} --system status >/dev/null 2>&1; then
            ${lib.optionalString (cfg.operatorUser != null) ''
              ${ray} --system set-operator ${lib.escapeShellArg cfg.operatorUser}
            ''}

            ${ray} --system firewall ${if cfg.firewall.enable then "on" else "off"}
            exit 0
          fi

          attempt=$((attempt + 1))
          ${pkgs.coreutils}/bin/sleep 1
        done

        echo "Rayfish daemon did not become ready" >&2
        exit 1
      '';
    in
    {
      options.services.rayfish = {
        enable = lib.mkEnableOption "Rayfish mesh VPN";

        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.rayfish;
          defaultText = lib.literalExpression "pkgs.rayfish";
          description = "Rayfish package.";
        };

        operatorUser = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "User authorized to run mutating Rayfish commands.";
        };

        firewall.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to enable Rayfish's mesh firewall.";
        };

        allowedTCPPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [ ];
          description = "TCP ports allowed on rayfish0.";
        };

        allowedUDPPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [ ];
          description = "UDP ports allowed on rayfish0.";
        };
      };

      config = lib.mkIf cfg.enable {
        boot.kernelModules = [ "tun" ];

        environment.systemPackages = [ cfg.package ];

        users.groups.rayfish = { };

        networking.firewall.interfaces.rayfish0 = {
          allowedTCPPorts = cfg.allowedTCPPorts;
          allowedUDPPorts = cfg.allowedUDPPorts;
        };

        systemd.services.rayfish = {
          description = "Rayfish P2P mesh VPN";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];

          serviceConfig = {
            Type = "simple";
            ExecStart = "${ray} daemon";
            ExecStartPost = postStart;
            ExecStopPost = "-${ray} daemon --cleanup";

            Restart = "on-failure";
            RestartSec = "5s";
            TimeoutStartSec = "35s";
            TimeoutStopSec = "20s";

            Group = "rayfish";
            UMask = "0027";

            StateDirectory = "rayfish";
            StateDirectoryMode = "0750";
            LogsDirectory = "rayfish";
            LogsDirectoryMode = "0750";
          };
        };
      };
    };
}
