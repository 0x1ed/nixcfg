{
  hosts = [ "woz" ];

  nixos =
    {
      inputs,
      lib,
      config,
      pkgs,
      mv,
      modulesPath,
      ...
    }:
    let
      dpmsKick = pkgs.writeShellScript "dpms-kick" ''
        ${lib.getExe pkgs.wlopm} --off '*'
        ${lib.getExe pkgs.wlopm} --on '*'
      '';

      # kernels are cross built from my desktop
      crossPkgs = import inputs.nixpkgs {
        localSystem = "x86_64-linux";
        crossSystem = "aarch64-linux";
        overlays = [
          inputs.apple-silicon.overlays.default
        ];
      };

      linuxAsahi =
        crossPkgs.callPackage
          (
            {
              stdenv,
              lib,
              fetchFromGitHub,
              buildLinux,
              linuxPackagesFor,
              _kernelPatches ? [ ],
            }:
            let
              kernel =
                (buildLinux {
                  inherit stdenv lib;

                  pname = "linux-asahi-fairydust";
                  version = "7.1.13";
                  modDirVersion = "7.1.13";
                  extraMeta.branch = "7.1";

                  src = fetchFromGitHub {
                    owner = "AsahiLinux";
                    repo = "linux";
                    rev = "ce9f2eba72c061a50b2d790450e90af3439d8c24";
                    hash = "sha256-W3yMSUe6xa+M/X0k86kbCS4g3d7jJmO3WV9L/5rQRhI=";
                  };

                  kernelPatches = [
                    {
                      name = "Apple CIO reset driver";
                      patch = ./patches/reset-apple-cio.patch;
                    }
                    {
                      name = "Asahi config";
                      patch = null;

                      structuredExtraConfig = with lib.kernel; {
                        ARM64_16K_PAGES = yes;
                        ARM64_MEMORY_MODEL_CONTROL = yes;
                        ARM64_ACTLR_STATE = yes;
                        APPLE_WATCHDOG = yes;
                        APPLE_M1_CPU_PMU = yes;
                        HID_APPLE = module;
                        APPLE_PMGR_MISC = yes;
                        APPLE_PMGR_PWRSTATE = yes;
                        RESET_CONTROLLER = yes;
                        RESET_APPLE_CIO = module;
                      };

                      features.rust = true;
                    }
                  ]
                  ++ _kernelPatches;
                }).overrideAttrs
                  (old: {
                    makeFlags = (old.makeFlags or [ ]) ++ [ "-j20" ];
                    propagatedBuildOutputs = [ ];
                  });
            in
            lib.recurseIntoAttrs (linuxPackagesFor kernel)
          )
          {
            _kernelPatches = config.boot.kernelPatches;
          };
    in
    {
      imports = [
        (modulesPath + "/installer/scan/not-detected.nix")
      ];

      boot.initrd.availableKernelModules = {
        usb_storage = true;
        usbhid = true;
        thunderbolt_apple = lib.mkForce false;
      };

      nixpkgs.overlays = [
        (_final: prev: {
          # silent uboot
          uboot-asahi = prev.uboot-asahi.overrideAttrs (old: {
            postPatch =
              (old.postPatch or "")
              +
              # bash
              ''
                cat >> configs/${old.defconfig} <<'EOF'
                CONFIG_SILENT_CONSOLE=y
                CONFIG_BOOTDELAY=1
                EOF
                # force silent
                sed -i '/static bool console_update_silent(void)/,/^}/ s/^{/{\n\tgd->flags |= GD_FLG_SILENT;\n\treturn false;/' common/console.c

                # suppress the uboot version info line
                sed -i '/^int console_announce_r(void)/,/^}/ s/^{/{\n\tif (gd->flags \& GD_FLG_SILENT)\n\t\treturn 0;/' common/console.c

                # suppress uboot image
                sed -i 's/ret = show_splash(dev);/ret = 0;/g' drivers/video/video-uclass.c
              '';
          });
        })
      ];

      hardware.asahi = {
        enable = true;
        avd.enable = false;
        peripheralFirmwareDirectory = inputs.asahi-firmware;
      };

      packages = [ mv.versions.avd-fw."0.2" ];

      boot.kernelPackages = lib.mkForce (
        linuxAsahi.extend (
          _final: prev: {
            inherit (pkgs.linuxPackages) cpupower;

            evdi = prev.evdi.overrideAttrs (old: {
              nativeBuildInputs = old.nativeBuildInputs ++ [
                crossPkgs.buildPackages.pkg-config
              ];

              buildInputs = [
                linuxAsahi.kernel
                pkgs.libdrm
              ];

              # Python bindings are not installed by nixpkgs.
              postBuild = ''
                make library PKG_CONFIG="$PKG_CONFIG"
              '';
            });
          }
        )
      );

      persist.directories = [
        "/root/.ssh"
      ];

      # NOTE: for next build: override kernels to use 20 cores explicitely, maybe don't use the nixpkgs from the apple-silicon input to save a nixpkgs instance ig
      nix.buildMachines = [
        {
          hostName = "cray";
          systems = [ "x86_64-linux" ];
          protocol = "ssh-ng";

          maxJobs = 2;

          sshUser = config.me.user;
          sshKey = "/root/.ssh/nix_builder";
          supportedFeatures = [
            "benchmark"
            "big-parallel"
            "kvm"
            "nixos-test"
          ];
        }
      ];

      nix.distributedBuilds = true;

      me.desktop.startup.dpms-kick.cmd = "${dpmsKick}";

      boot.initrd.kernelModules = [ ];
      boot.kernelModules = [ ];
      boot.extraModulePackages = [ ];

      nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
    };
}
