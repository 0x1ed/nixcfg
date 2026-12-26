{
  flake.modules.nixos.custom =
    {
      config,
      lib,
      pkgs,
      ...
    }:

    let
      cfg = config.services.rayfish;
      ray = "${lib.getBin cfg.package}/bin/ray";

      postStart = pkgs.writeShellScript "rayfish-post-start" ''
        set -eu

        attempt=0
        while [ "$attempt" -lt 30 ]; do
          if ${ray} --system status >/dev/null 2>&1; then
            ${lib.optionalString (cfg.operatorUser != null) ''
              ${ray} --system set-operator ${lib.escapeShellArg cfg.operatorUser}
            ''}

            ${ray} --system firewall ${if cfg.firewall.enable then "on" else "off"}
            exit 0
          fi

          attempt=$((attempt + 1))
          ${pkgs.coreutils}/bin/sleep 1
        done

        echo "Rayfish daemon did not become ready" >&2
        exit 1
      '';

      guiProxy =
        pkgs.writeText "rayfish-gui-proxy.py"
          # python
          ''
            import os
            from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
            from urllib.error import HTTPError, URLError
            from urllib.request import Request, urlopen

            token = os.environ["RAYFISH_GUI_TOKEN"]
            backend = int(os.environ["RAYFISH_GUI_BACKEND_PORT"])
            listen = int(os.environ["RAYFISH_GUI_LISTEN_PORT"])


            class Proxy(BaseHTTPRequestHandler):
                def forward(self):
                    path = self.path
                    if self.command == "GET":
                        path += ("&" if "?" in path else "?") + f"token={token}"

                    size = int(self.headers.get("Content-Length", "0"))
                    if size > 65536:
                        self.send_error(413)
                        return

                    headers = {
                        k: v for k, v in self.headers.items()
                        if k.lower() not in {"host", "connection", "content-length", "x-rayfish-token"}
                    }
                    if self.command == "POST":
                        headers["x-rayfish-token"] = token

                    request = Request(
                        f"http://127.0.0.1:{backend}{path}",
                        data=self.rfile.read(size) if size else None,
                        headers=headers,
                        method=self.command,
                    )
                    try:
                        response = urlopen(request, timeout=310)
                    except HTTPError as error:
                        response = error
                    except URLError as error:
                        self.send_error(502, str(error))
                        return

                    data = response.read()
                    self.send_response(response.getcode())
                    for key, value in response.headers.items():
                        if key.lower() not in {"connection", "content-length", "transfer-encoding", "date", "server"}:
                            self.send_header(key, value)
                    self.send_header("Content-Length", str(len(data)))
                    self.end_headers()
                    self.wfile.write(data)
                    response.close()

                do_GET = do_POST = forward

                def log_message(self, *_args):
                    pass


            ThreadingHTTPServer(("127.0.0.1", listen), Proxy).serve_forever()
          '';

      guiService = pkgs.writeShellScript "rayfish-gui" ''
        set -eu

        log="$RUNTIME_DIRECTORY/gui.log"

        ${ray} --system gui --port ${toString cfg.gui.backendPort} --no-open >"$log" 2>&1 &
        gui_pid=$!
        proxy_pid=

        cleanup() {
          trap - EXIT INT TERM
          if [ -n "$proxy_pid" ]; then
            kill "$proxy_pid" 2>/dev/null || true
          fi
          kill "$gui_pid" 2>/dev/null || true
          if [ -n "$proxy_pid" ]; then
            wait "$proxy_pid" 2>/dev/null || true
          fi
          wait "$gui_pid" 2>/dev/null || true
        }

        trap cleanup EXIT
        trap 'exit 0' INT TERM

        token=""
        attempt=0
        while [ "$attempt" -lt 100 ]; do
          token="$(
            ${pkgs.gnused}/bin/sed -n 's/.*[?&]token=\([0-9a-f]*\).*/\1/p' "$log" |
              ${pkgs.coreutils}/bin/head -n 1
          )"

          if [ -n "$token" ]; then
            break
          fi

          if ! kill -0 "$gui_pid" 2>/dev/null; then
            ${pkgs.coreutils}/bin/cat "$log" >&2
            exit 1
          fi

          attempt=$((attempt + 1))
          ${pkgs.coreutils}/bin/sleep 0.1
        done

        if [ -z "$token" ]; then
          echo "Rayfish GUI did not report its startup token" >&2
          ${pkgs.coreutils}/bin/cat "$log" >&2
          exit 1
        fi

        RAYFISH_GUI_TOKEN="$token" \
        RAYFISH_GUI_BACKEND_PORT="${toString cfg.gui.backendPort}" \
        RAYFISH_GUI_LISTEN_PORT="${toString cfg.gui.port}" \
          ${lib.getExe pkgs.python3} ${guiProxy} &
        proxy_pid=$!

        set +e
        wait -n "$gui_pid" "$proxy_pid"
        status=$?
        set -e
        exit "$status"
      '';
    in
    {
      options.services.rayfish = {
        enable = lib.mkEnableOption "Rayfish mesh VPN";

        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.rayfish;
          defaultText = lib.literalExpression "pkgs.rayfish";
          description = "Rayfish package.";
        };

        operatorUser = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "User authorized to run mutating Rayfish commands.";
        };

        firewall.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to enable Rayfish's mesh firewall.";
        };

        allowedTCPPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [ ];
          description = "TCP ports allowed on rayfish0.";
        };

        allowedUDPPorts = lib.mkOption {
          type = lib.types.listOf lib.types.port;
          default = [ ];
          description = "UDP ports allowed on rayfish0.";
        };

        gui = {
          enable = lib.mkEnableOption "the Rayfish browser GUI";

          port = lib.mkOption {
            type = lib.types.port;
            default = 8766;
            description = "Loopback port for the token-injecting Rayfish GUI proxy.";
          };

          backendPort = lib.mkOption {
            type = lib.types.port;
            default = 8765;
            description = "Loopback port used by ray gui itself.";
          };
        };
      };

      config = lib.mkIf cfg.enable {
        boot.kernelModules = [ "tun" ];

        environment.systemPackages = [ cfg.package ];

        users.groups.rayfish = { };

        networking.firewall.interfaces.rayfish0 = {
          allowedTCPPorts = cfg.allowedTCPPorts;
          allowedUDPPorts = cfg.allowedUDPPorts;
        };

        systemd.services.rayfish = {
          description = "Rayfish P2P mesh VPN";
          wantedBy = [ "multi-user.target" ];
          wants = [ "network-online.target" ];
          after = [ "network-online.target" ];
          path = [ pkgs.nftables ];

          serviceConfig = {
            Type = "simple";
            ExecStart = "${ray} daemon";
            ExecStartPost = postStart;
            ExecStopPost = "-${ray} daemon --cleanup";

            Restart = "on-failure";
            RestartSec = "5s";
            TimeoutStartSec = "35s";
            TimeoutStopSec = "20s";

            Group = "rayfish";
            UMask = "0027";

            StateDirectory = "rayfish";
            StateDirectoryMode = "0750";
            LogsDirectory = "rayfish";
            LogsDirectoryMode = "0750";
          };
        };

        systemd.services.rayfish-gui = lib.mkIf cfg.gui.enable {
          description = "Rayfish browser GUI and local token proxy";
          wantedBy = [ "multi-user.target" ];
          requires = [ "rayfish.service" ];
          after = [ "rayfish.service" ];

          serviceConfig = {
            Type = "simple";
            ExecStart = guiService;

            Restart = "always";
            RestartSec = "2s";
            TimeoutStopSec = "10s";

            RuntimeDirectory = "rayfish-gui";
            RuntimeDirectoryMode = "0700";
            UMask = "0077";
            KillMode = "control-group";
          };
        };
      };
    };
}
