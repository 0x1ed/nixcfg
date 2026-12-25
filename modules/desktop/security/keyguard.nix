{
  flake.modules.nixos.desktop =
    {
      pkgs,
      config,
      ...
    }:
    let
      keyguard = pkgs.callPackage ./_keyguard/package.nix { };

      keyguardDataHome = "/persist/home/${config.me.user}/.local/share";
      # wrapped to set scaling properly and because it doesn't like writing to a mountpoint (preservation)
      keyguardLauncher = pkgs.writeShellScriptBin "keyguard" ''
        export XDG_DATA_HOME="${keyguardDataHome}"
        export JAVA_TOOL_OPTIONS="''${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }-Dkeyguard.uiScale=${toString config.me.desktop.scaling}"
        exec ${keyguard}/bin/Keyguard "$@"
      '';
    in
    {
      unfree-packages = [ "keyguard" ];

      packages = [ keyguardLauncher ];

      persistUser.directories = [
        {
          directory = ".local/share/keyguard";
          mode = "0700";
        }
        {
          directory = ".local/share/keyguard.instance";
          mode = "0700";
        }
      ];

      xdg.desktopEntries."com.artemchep.keyguard" = {
        name = "Keyguard";
        comment = "Password manager";
        exec = "${keyguardLauncher}/bin/keyguard";
        icon = "dialog-password";
        terminal = false;
        categories = [
          "Utility"
          "Security"
        ];
        settings = {
          StartupWMClass = "com-artemchep-keyguard-MainKt";
        };
      };

      hj.xdg.config.files."net.imput.helium/NativeMessagingHosts/com.artemchep.keyguard.json".text =
        builtins.toJSON
          {
            name = "com.artemchep.keyguard";
            description = "Keyguard browser connector";
            path = "${keyguard}/lib/app/resources/keyguard-browser-host";
            type = "stdio";
            allowed_origins = [
              "chrome-extension://pbgoonibllaljhcpadklliddccmhdehh/"
            ];
          };
    };
}
