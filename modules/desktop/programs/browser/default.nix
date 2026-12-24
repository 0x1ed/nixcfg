{ self, ... }:

{
  flake.modules.nixos.desktop =
    { config, ... }:
    {
      persistUser.directories = [ ".local/share/pki" ];

      xdg.mimeApps =
        let
          inherit (self.lib) mapMimeEntries;
          inherit (config.me.desktop) browser;
        in
        {
          defaultApplications = mapMimeEntries [
            "x-scheme-handler/http"
            "x-scheme-handler/https"
            "x-scheme-handler/chrome"
            "x-scheme-handler/mailto"
          ] browser;

          associations.added = mapMimeEntries [
            "x-scheme-handler/http"
            "x-scheme-handler/https"
            "x-scheme-handler/chrome"
          ] browser;
        };
    };

  flake.modules.generic.desktop =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      options.me.desktop.browser = lib.mkOption {
        type = lib.types.str;
        default = "helium";
        description = "Default browser";
      };

      config = {
        vars.BROWSER = config.me.desktop.browser;
        packages = [ pkgs.firefox ];

        me.desktop = {
          assign =
            let
              inherit (config.me.desktop) browser;
              browserPascalCase =
                lib.strings.toUpper (builtins.substring 0 1 browser)
                + builtins.substring 1 ((builtins.stringLength browser) - 1) browser;
            in
            [
              {
                type = "appid";
                name = browserPascalCase;
                workspace = "3";
              }
            ];

          bindings."Mod+w" = config.me.desktop.browser;
        };
      };
    };
}
