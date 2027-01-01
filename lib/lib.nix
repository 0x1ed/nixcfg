{
  mapMimeEntries =
    list: desktopEntry:
    builtins.listToAttrs (
      map (mimetype: {
        name = mimetype;
        value = desktopEntry + ".desktop";
      }) list
    );

  mkLaunchdAgent =
    {
      name,
      command,
      background ? true,
      extraConfig ? { },
    }:
    {
      inherit command;
      serviceConfig = {
        Label = name;
        KeepAlive = background;
        RunAtLoad = true;
        ProcessType = if background then "Background" else null;
        StandardOutPath = "/tmp/${name}.out";
        StandardErrorPath = "/tmp/${name}.out";
      }
      // extraConfig;
    };

  mkBtrfsSubvolumes =
    {
      swapSize ? "8G",
    }:
    let
      mountOptions = [
        "noatime"
        "compress=zstd"
      ];
    in
    {
      "@blank" = { };
      "@root" = {
        mountpoint = "/";
        inherit mountOptions;
      };
      "@log" = {
        mountpoint = "/var/log";
        inherit mountOptions;
      };
      "@nix" = {
        mountpoint = "/nix";
        inherit mountOptions;
      };
      "@persist" = {
        mountpoint = "/persist";
        inherit mountOptions;
      };
      "@snapshots" = {
        mountpoint = "/snapshots";
        inherit mountOptions;
      };
      "@home" = {
        mountpoint = "/home";
        inherit mountOptions;
      };
      "@swap" = {
        mountpoint = "/swap/swapfile";
        swap.swapfile.size = swapSize;
      };
    };
}
