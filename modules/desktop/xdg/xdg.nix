{
  tag = "desktop";

  nixos = {
    xdg.mimeApps.enable = true;

    xdg.desktopEntries = {
      modrinth = {
        exec = "env WEBKIT_DISABLE_DMABUF_RENDERER=1 modrinth-app";
        name = "Minecraft";
        type = "Application";
        categories = [ "Game" ];
      };
    };

    xdg.portal.enable = true;
  };
}
