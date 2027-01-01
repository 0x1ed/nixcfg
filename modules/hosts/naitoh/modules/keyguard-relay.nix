{
  hosts = [ "naitoh" ];

  nixos = {
    me.services.keyguard-relay = {
      subdomain = "keyguard-relay";
      port = 7400;
      visible = false;
    };

    virtualisation.oci-containers.containers.keyguard-relay =
      let
        name = "ghcr.io/achep/keyguard-relay";
        version = "latest";
      in
      {
        image = name + ":" + version;
        pull = "always";

        environment = {
          RELAY_BIND = "127.0.0.1:7400";
          RELAY_MAILBOX_DIR = "/data";
          TRUST_PROXY = "127.0.0.1/32";
          RUST_LOG = "info";
        };

        volumes = [
          "/persist/var/lib/keyguard-relay:/data"
        ];

        extraOptions = [
          "--network=host"
          "--read-only"
          "--cap-drop=ALL"
          "--security-opt=no-new-privileges"
        ];
      };

    systemd.tmpfiles.rules = [
      "d /persist/var/lib/keyguard-relay 0700 65532 65532 -"
    ];
  };
}
