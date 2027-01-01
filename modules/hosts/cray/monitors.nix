{
  hosts = [ "cray" ];

  nixos =
    { lib, ... }:
    let
      all = map toString (lib.range 1 9);
    in
    {
      me.desktop.profiles = {
        desktop_dual = {
          primary = "HDMI-A-2";
          monitors = {
            HDMI-A-2 = {
              mode = "2560x1440@280Hz";
              scaling = 1.25;
              tags = lib.remove "5" all;
              position = {
                x = 1920;
                y = 0;
              };
            };
            HDMI-A-1 = {
              mode = "1920x1080@240Hz";
              tags = [ "5" ];
              position = {
                x = 0;
                y = 36;
              };
            };
          };
        };
        desktop_right_only = {
          primary = "HDMI-A-2";
          monitors.HDMI-A-2.tags = all;
        };
        desktop_left_only = {
          primary = "HDMI-A-1";
          monitors.HDMI-A-1.tags = all;
        };
      };
    };
}
