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

      guiProxy = pkgs.writeText "rayfish-gui-proxy.py" ''
        import http.client
        import os
        from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

        TOKEN = os.environ["RAYFISH_GUI_TOKEN"]
        BACKEND_PORT = int(os.environ["RAYFISH_GUI_BACKEND_PORT"])
        LISTEN_PORT = int(os.environ["RAYFISH_GUI_LISTEN_PORT"])
        MAX_BODY = 64 * 1024
        BACKEND_TIMEOUT = 310

        HOP_BY_HOP = {
            "connection",
            "keep-alive",
            "proxy-authenticate",
            "proxy-authorization",
            "te",
            "trailer",
            "transfer-encoding",
            "upgrade",
            "host",
            "content-length",
            "x-rayfish-token",
        }


        class Handler(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def forward(self):
                self.close_connection = True

                try:
                    length = int(self.headers.get("Content-Length", "0"))
                except ValueError:
                    self.send_error(400)
                    return

                if length < 0 or length > MAX_BODY:
                    self.send_error(413)
                    return

                body = self.rfile.read(length) if length else None
                path = self.path

                if self.command == "GET":
                    path += ("&" if "?" in path else "?") + "token=" + TOKEN

                headers = {
                    key: value
                    for key, value in self.headers.items()
                    if key.lower() not in HOP_BY_HOP
                }
                if self.command == "POST":
                    headers["x-rayfish-token"] = TOKEN
                headers["Connection"] = "close"

                conn = http.client.HTTPConnection(
                    "127.0.0.1", BACKEND_PORT, timeout=BACKEND_TIMEOUT
                )
                try:
                    conn.request(self.command, path, body=body, headers=headers)
                    response = conn.getresponse()
                    data = response.read()
                except (OSError, http.client.HTTPException) as error:
                    self.send_error(502, explain=str(error))
                    return
                finally:
                    conn.close()

                self.send_response(response.status)
                for key, value in response.getheaders():
                    if key.lower() not in HOP_BY_HOP:
                        self.send_header(key, value)
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()

                try:
                    self.wfile.write(data)
                except (BrokenPipeError, ConnectionResetError):
                    pass

            do_GET = forward
            do_POST = forward

            def log_message(self, *_args):
                pass


        server = ThreadingHTTPServer(("127.0.0.1", LISTEN_PORT), Handler)
        server.daemon_threads = True
        server.serve_forever()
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
