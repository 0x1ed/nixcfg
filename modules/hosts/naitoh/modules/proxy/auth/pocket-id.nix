{
  hosts = [ "naitoh" ];

  nixos =
    {
      mv,
      lib,
      config,
      ...
    }:
    {
      options.me.oidcSubject = lib.mkOption {
        type = lib.types.str;
        default = "9390fece-d8a0-40d1-a176-d8813e991a08";
        description = "Pocket ID user subject identifier";
      };

      config = {
        me.services.pocket-id = {
          subdomain = "id";
          port = 1411;
        };

        me.hostSecrets."pocket-id/encryption_key" = { };

        services.pocket-id = {
          enable = true;
          package = mv.latest.pocket-id;
          credentials.ENCRYPTION_KEY = config.sops.secrets."pocket-id/encryption_key".path;
          settings = {
            APP_URL = config.me.services.pocket-id.url;
            APP_NAME = "0xaa";
            APPEARANCE = builtins.toJSON {
              layout = "sidebar";
            };
            LOGO_LIGHT_PATH = "${./branding/logo-light.png}";
            LOGO_DARK_PATH = "${./branding/logo-dark.png}";
            FAVICON_PATH = "${./branding/favicon.png}";
            BACKGROUND_IMAGE_PATH = "${./branding/background.jpg}";
            EMAIL_LOGO_PATH = "${./branding/logo-light.png}";
            HOST = "127.0.0.1";
            PORT = 1411;
            TRUST_PROXY = true;
            ANALYTICS_DISABLED = true;
            ALLOW_INSECURE_CALLBACK_URLS = false;
            DISABLE_RATE_LIMITING = true;
            VERSION_CHECK_DISABLED = "true";

            UI_CONFIG_DISABLED = true;
            REQUIRE_USER_EMAIL = true;
            ALLOW_USER_SIGNUPS = "withToken";
            SIGNUP_DEFAULT_USER_GROUP_IDS = builtins.toJSON [
              "a53e501d-2f5f-45df-99bf-17c093a6e243"
            ];
          };
        };

        persist.directories = [
          {
            directory = config.services.pocket-id.dataDir;
            inherit (config.services.pocket-id) user group;
            mode = "0700";
          }
        ];
      };
    };
}
