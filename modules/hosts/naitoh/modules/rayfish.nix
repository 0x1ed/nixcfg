{
  flake.modules.nixos.naitoh =
    { config, ... }:
    {
      services.rayfish.gui.enable = true;

      me.services.rayfish = {
        subdomain = "ray";
        port = config.services.rayfish.gui.port;
        sso = true;
        visible = false;
      };
    };
}
