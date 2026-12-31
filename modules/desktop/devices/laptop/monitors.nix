{
  flake.modules.nixos.laptop =
    { lib, ... }:
    let
      all = map toString (lib.range 1 9);
    in
    {
      me.desktop.profiles = {
        dual = {
          primary = "DP-1";
          monitors = {
            DP-1 = {
              criteria = "iiyama Corporation PL2701QS 1279462601049";
              mode = "2560x1440@280Hz";
              scaling = 1.25;
              tags = lib.remove "5" all;
              position = {
                x = 0;
                y = 0;
              };
            };
            eDP-1 = {
              scaling = 1.8;
              tags = [ "5" ];
              position = {
                # vertically centered to external monitor
                x = 313;
                y = 1152;
              };
            };
          };
        };
        dualAway = {
          primary = "DP-1";
          monitors = {
            DP-1 = {
              tags = lib.remove "5" all;
              position = {
                x = 0;
                y = 0;
              };
            };
            eDP-1 = {
              scaling = 1.8;
              tags = [ "5" ];
              position = {
                # vertically centered to external monitor
                x = 249;
                y = 1080;
              };
            };
          };
        };
        laptop = {
          primary = "eDP-1";
          monitors.eDP-1 = {
            tags = all;
            scaling = 1.8;
          };
        };
      };
    };
}
