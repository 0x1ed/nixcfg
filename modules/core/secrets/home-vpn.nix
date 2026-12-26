{ self, ... }:

{
  flake.modules.nixos.homeVpn =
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

  flake.modules.nixos.homeVpnClient = {
    imports = [ self.modules.nixos.homeVpn ];

    networking.firewall.checkReversePath = "loose";

    services.tailscale = {
      useRoutingFeatures = "client";
      extraSetFlags = [ "--accept-routes" ];
    };
  };

  flake.modules.nixos.naitoh =
    { config, ... }:
    {
      imports = [ self.modules.nixos.homeVpn ];

      services.rayfish.gui.enable = true;

      me.services.rayfish = {
        subdomain = "ray";
        port = config.services.rayfish.gui.port;
        sso = true;
      };

      services.tailscale = {
        useRoutingFeatures = "server";
        extraSetFlags = [
          "--advertise-routes=${config.me.host.ip}/32"
        ];
      };
    };
}
