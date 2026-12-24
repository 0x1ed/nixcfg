{
  flake.modules.nixos.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      keyguard = pkgs.callPackage ./_keyguard.nix { };
    in
    {
      unfree-packages = [ "keyguard" ];

      packages = [ keyguard ];

      hj.xdg.data.files = {
        "applications/keyguard.desktop".text = ''
          [Desktop Entry]
          Type=Application
          Name=Keyguard
          Comment=Password manager
          Exec=${pkgs.coreutils}/bin/env JAVA_TOOL_OPTIONS=-Dkeyguard.uiScale=${toString config.me.desktop.scaling} ${keyguard}/bin/keyguard
          Icon=dialog-password
          Categories=Utility;Security;
          Terminal=false
        '';
      };

      hj.xdg.config.files."net.imput.helium/NativeMessagingHosts/com.artemchep.keyguard.json".text =
        builtins.toJSON
          {
            name = "com.artemchep.keyguard";
            description = "Keyguard browser connector";
            path = "${keyguard}/lib/app/resources/keyguard-browser-host";
            type = "stdio";
            allowed_origins = [ "chrome-extension://pbgoonibllaljhcpadklliddccmhdehh/" ];
          };
    };
}
