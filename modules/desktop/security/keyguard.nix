{
  flake.modules.nixos.desktop =
    {
      pkgs,
      config,
      ...
    }:
    let
      keyguard = pkgs.callPackage ./_keyguard.nix { };
      keyguardLauncher = pkgs.writeShellScriptBin "keyguard" ''
        export JAVA_TOOL_OPTIONS="''${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }-Dkeyguard.uiScale=${toString config.me.desktop.scaling}"
        exec ${keyguard}/bin/keyguard "$@"
      '';
    in
    {
      unfree-packages = [ "keyguard" ];

      packages = [ keyguard ];

      persistUser.directories = [
        ".local/share/keyguard"
        ".local/share/keyguard.instance"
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
