{
  flake.modules.generic.wayland =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      cfg = config.me.desktop;
    in
    {
      options.me.desktop = {
        # first matched profile wins so name matters
        profiles = lib.mkOption {
          type = lib.types.attrsOf (
            lib.types.submodule {
              options = {
                primary = lib.mkOption { type = lib.types.str; };
                monitors = lib.mkOption {
                  type = lib.types.attrsOf (
                    lib.types.submodule {
                      options = {
                        scaling = lib.mkOption {
                          type = lib.types.float;
                          default = 1.0;
                          description = "Monitor scaling factor";
                        };
                        tags = lib.mkOption {
                          type = lib.types.listOf lib.types.str;
                          default = [ ];
                        };
                        position = lib.mkOption {
                          type = lib.types.submodule {
                            options = {
                              x = lib.mkOption { type = lib.types.int; };
                              y = lib.mkOption { type = lib.types.int; };
                            };
                          };
                          default = {
                            x = 0;
                            y = 0;
                          };
                        };
                        criteria = lib.mkOption {
                          type = lib.types.nullOr lib.types.str;
                          default = null;
                          description = "Kanshi output criterion (manufacturer, model, serial)";
                        };

                        mode = lib.mkOption {
                          type = lib.types.nullOr lib.types.str;
                          default = null;
                          description = "Output mode, e.g. 2560x1440@280Hz or preferred";
                        };
                      };
                    }
                  );
                  default = { };
                };
              };
            }
          );
          default = { };
        };

        kanshiConfig = lib.mkOption {
          type = lib.types.str;
          readOnly = true;
          default = lib.concatStrings (
            map (
              name:
              let
                profile = cfg.profiles.${name};
              in
              ''
                profile ${name} {
                ${lib.concatStrings (
                  lib.mapAttrsToList (
                    monitor: output:
                    let
                      criteria = if output.criteria == null then monitor else output.criteria;
                    in
                    ''
                      output ${builtins.toJSON criteria} enable${
                        lib.optionalString (output.mode != null) " mode ${output.mode}"
                      } scale ${toString output.scaling} position ${toString output.position.x},${toString output.position.y}
                    ''
                  ) profile.monitors
                )}
                  exec ${lib.getExe cfg.monitorScript} ${name}
                }
              ''
            ) (builtins.attrNames cfg.profiles)
          );
        };
      };

      config = {
        packages = [ pkgs.kanshi ];

        systemd.user.services.kanshi = {
          description = "kanshi";
          wantedBy = [ "mango-session.target" ];
          partOf = [ "mango-session.target" ];

          serviceConfig = {
            ExecStart = "${lib.getExe pkgs.kanshi}";
            Restart = "always";
            RestartSec = 3;
          };
        };

        hj.xdg.config.files."kanshi/config".text = cfg.kanshiConfig;
      };
    };
}
