{
  flake.modules.nixos.desktop = { pkgs, ... }: {
    unfree-packages = [ "keyguard" ];

    packages = [ (pkgs.callPackage ./_keyguard.nix { }) ];
  };
}
