{
  flake.modules.nixos.desktop =
    {
      pkgs,
      ...
    }:
    {
      persistUser.directories = [
        ".local/share/jellyfin-desktop"
        ".local/share/nl.jknaapen.fladder"
      ];

      unfree-packages = [
        "mdk-sdk"
      ];

      xdg.desktopEntries.fladder = {
        exec = "env GDK_BACKEND=x11 fladder";
        name = "Fladder";
        icon = "fladder";
        type = "Application";
        categories = [
          "AudioVideo"
          "Video"
          "Player"
        ];
      };

      packages = with pkgs; [
        imagemagick
        # kdePackages.kdenlive
        ffmpeg

        sly
        gimp
        celluloid
        jellyfin-media-player
        fladder
      ];
    };
}
