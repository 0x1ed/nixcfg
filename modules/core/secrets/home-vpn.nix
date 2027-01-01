[
  {
    tag = "home-vpn";

    nixos =
      { mv, config, ... }:
      let
        inherit (config.me) user;
      in
      {
        persist.directories = [
          "/var/lib/tailscale"
          "/etc/rayfish"
          "/var/lib/rayfish"
          "/var/log/rayfish"
        ];

        services.rayfish = {
          enable = true;
          operatorUser = config.me.user;
          package = mv.latest.rayfish;
        };

        networking.firewall = {
          trustedInterfaces = [ config.services.tailscale.interfaceName ];
          allowedUDPPorts = [ config.services.tailscale.port ];
        };

        systemd.services.tailscaled.serviceConfig.Environment = [
          "TS_DEBUG_FIREWALL_MODE=nftables"
        ];

        services.tailscale = {
          enable = true;
          package = mv.latest.tailscale;
          extraSetFlags = [
            "--operator=${user}"
          ];
        };
      };
  }
  {
    tag = "home-vpn-client";

    nixos = {
      networking.firewall.checkReversePath = "loose";

      services.tailscale = {
        useRoutingFeatures = "client";
        extraSetFlags = [ "--accept-routes" ];
      };
    };
  }
  {
    hosts = [ "naitoh" ];

    nixos =
      { config, ... }:
      {
        services.rayfish.gui.enable = true;

        me.services.rayfish = {
          subdomain = "ray";
          inherit (config.services.rayfish.gui) port;
          sso = true;
        };
      };
  }
]
