{
  hosts = [ "naitoh" ];

  nixos =
    { pkgs, ... }:
    let
      port = 14320;
      stateDir = "/var/lib/passkey-inventory";

      html =
        pkgs.writeText "passkey-inventory.html"
          # html
          ''
            <!doctype html>
            <html lang="en">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
              <meta name="theme-color" content="#000000">
              <title>Passkeys</title>
              <style>
                :root {
                  color-scheme: dark;
                  font-family: system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
                  background: #000;
                  color: #fff;
                  font-synthesis: none;
                  text-rendering: optimizeLegibility;
                }
                * { box-sizing: border-box; }
                body {
                  margin: 0;
                  min-height: 100vh;
                  padding: max(16px, env(safe-area-inset-top)) 14px max(18px, env(safe-area-inset-bottom));
                  background: #000;
                }
                main { width: min(820px, 100%); margin: 0 auto; }
                header { display: flex; align-items: center; justify-content: space-between; gap: 12px; margin: 2px 0 18px; }
                h1 { margin: 0; font-size: 1.2rem; line-height: 1.3; font-weight: 600; }
                button, input, select { font: inherit; }
                input, select {
                  min-width: 0;
                  min-height: 40px;
                  padding: 8px 9px;
                  color: #fff;
                  background: #000;
                  border: 1px solid #444;
                  border-radius: 0;
                }
                input:focus, select:focus, button:focus-visible { outline: 1px solid #fff; outline-offset: 2px; }
                button {
                  min-height: 40px;
                  padding: 7px 12px;
                  color: #fff;
                  background: #000;
                  border: 1px solid #555;
                  border-radius: 0;
                  cursor: pointer;
                }
                button:active { background: #333; }
                .add { display: flex; gap: 7px; margin-bottom: 18px; }
                .add input { flex: 1; }
                .filter-toggle { min-height: 32px; padding: 5px 9px; color: #999; border-color: #444; font-size: .75rem; }
                .filter-toggle[aria-pressed="true"] { color: #000; background: #fff; border-color: #fff; }
                .key-head { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; margin-bottom: 12px; }
                .key-head label { display: block; min-width: 0; }
                .key-head span { display: block; margin-bottom: 4px; color: #888; font-size: .72rem; }
                .key-head input { width: 100%; min-height: 34px; padding: 5px 7px; font-size: .8rem; }
                #sites { border-top: 1px solid #444; }
                .site { padding: 12px 0 14px; border-bottom: 1px solid #444; }
                .site-top { display: flex; align-items: center; gap: 8px; margin-bottom: 10px; }
                .site-name { flex: 1; width: 100%; min-height: 36px; padding: 5px 0; border-color: transparent; font-weight: 600; }
                .site-name:focus { padding-left: 8px; border-color: #fff; }
                .remove { flex: 0 0 34px; width: 34px; min-height: 34px; padding: 0; color: #999; border-color: transparent; font-size: 1.25rem; }
                .remove:hover { color: #fff; border-color: #555; }
                .key-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 10px; }
                .key-block { min-width: 0; }
                .key-title { margin-bottom: 7px; color: #aaa; font-size: .76rem; }
                .field-row { display: flex; align-items: center; justify-content: space-between; gap: 7px; min-height: 32px; }
                .field-row + .field-row { margin-top: 5px; }
                .field-label { flex: 0 0 auto; color: #ddd; font-size: .78rem; }
                .segmented { display: inline-flex; min-width: 0; }
                .segmented button { box-sizing: border-box; flex: 0 0 26px; width: 26px; min-width: 26px; min-height: 26px; height: 26px; padding: 0; border-color: #555; color: #bbb; font-size: .68rem; }
                .segmented button + button { border-left: 0; }
                .segmented button.both { position: relative; overflow: hidden; }
                .segmented button.both::before { content: '''; position: absolute; z-index: 0; left: 2px; top: 50%; width: 22px; border-top: 1px solid currentColor; transform: rotate(-45deg); }
                .segmented button.both .both-r,
                .segmented button.both .both-n { position: absolute; z-index: 1; font-size: .62rem; line-height: 1; font-weight: 600; }
                .segmented button.both .both-r { top: 3px; left: 3px; }
                .segmented button.both .both-n { right: 3px; bottom: 3px; }
                .segmented button[aria-pressed="true"] { color: #000; background: #fff; border-color: #fff; }
                .empty { padding: 16px 0; color: #888; font-size: .9rem; }
                .status { min-height: 18px; margin-top: 10px; color: #777; font-size: .7rem; }
                @media (max-width: 560px) {
                  body { padding-left: 12px; padding-right: 12px; }
                  .key-head { gap: 7px; }
                  .key-grid { grid-template-columns: 1fr; gap: 8px; }
                  .key-block { display: grid; grid-template-columns: 62px minmax(0, 1fr); align-items: center; gap: 7px; }
                  .key-title { margin: 0; }
                  .field-row { justify-content: flex-start; gap: 8px; }
                  .field-label { width: 49px; font-size: .75rem; }
                  .site { padding: 11px 0 12px; }
                }
              </style>
            </head>
            <body>
              <main>
                <header>
                  <h1>Passkeys</h1>
                  <button id="outOfSyncOnly" class="filter-toggle" type="button" aria-pressed="false">Out of sync</button>
                </header>

                <form class="add" id="addForm">
                  <input id="newSite" type="text" placeholder="Website" autocomplete="off" required aria-label="Website">
                  <button type="submit">Add</button>
                </form>

                <div class="key-head" aria-label="Security key names">
                  <label><span>Key 1</span><input id="key0" value="Key 1" maxlength="32" aria-label="First key name"></label>
                  <label><span>Key 2</span><input id="key1" value="Key 2" maxlength="32" aria-label="Second key name"></label>
                  <label><span>Key 3</span><input id="key2" value="Key 3" maxlength="32" aria-label="Third key name"></label>
                </div>

                <section id="sites" aria-live="polite"></section>
                <div class="status" id="status" aria-live="polite">Loading</div>
              </main>

              <script>
                (() => {
                  'use strict';
                  const PASSKEY_TYPES = ['none', 'resident', 'nonresident', 'both'];
                  const defaults = () => ({ version: 3, keys: ['Key 1', 'Key 2', 'Key 3'], sites: [] });
                  const $ = id => document.getElementById(id);
                  let data = defaults();
                  let showOutOfSyncOnly = false;
                  let saveTimer;
                  let saving = false;
                  let saveAgain = false;

                  function makeId() {
                    return globalThis.crypto?.randomUUID?.() || `''${Date.now()}-''${Math.random().toString(16).slice(2)}`;
                  }
                  function normalizeCredential(value) {
                    if (value && typeof value === 'object') {
                      return {
                        totp: Boolean(value.totp),
                        passkey: PASSKEY_TYPES.includes(value.passkey) ? value.passkey : 'none'
                      };
                    }
                    // Migrate entries from the earlier combined-select version.
                    const legacy = {
                      unknown: [false, 'none'], none: [false, 'none'],
                      totp: [true, 'none'], resident: [false, 'resident'],
                      nonresident: [false, 'nonresident'],
                      'totp-resident': [true, 'resident'],
                      'totp-nonresident': [true, 'nonresident']
                    }[value] || [false, 'none'];
                    return { totp: legacy[0], passkey: legacy[1] };
                  }
                  function clean(raw) {
                    if (!raw || typeof raw !== 'object' || !Array.isArray(raw.sites)) return defaults();
                    return {
                      version: 3,
                      keys: [0, 1, 2].map(i => String(raw.keys?.[i] || `Key ''${i + 1}`).slice(0, 32)),
                      sites: raw.sites.filter(s => s && typeof s.name === 'string').map(s => ({
                        id: String(s.id || makeId()),
                        name: s.name.slice(0, 120),
                        credentials: [0, 1, 2].map(i => normalizeCredential(s.credentials?.[i])),
                        updatedAt: Number.isFinite(s.updatedAt) ? Math.max(0, Math.trunc(s.updatedAt)) : 0
                      })).sort((a, b) => b.updatedAt - a.updatedAt)
                    };
                  }
                  async function save() {
                    if (saving) {
                      saveAgain = true;
                      return;
                    }
                    saving = true;
                    try {
                      do {
                        saveAgain = false;
                        const response = await fetch('/api/state', {
                          method: 'PUT',
                          headers: { 'Content-Type': 'application/json' },
                          body: JSON.stringify(data),
                          cache: 'no-store'
                        });
                        if (!response.ok) throw new Error('Save failed');
                      } while (saveAgain);
                      $('status').textContent = 'Saved';
                    } catch (_) {
                      $('status').textContent = 'Save failed';
                    } finally {
                      saving = false;
                      if (saveAgain) save();
                    }
                  }
                  function touch(site) {
                    site.updatedAt = Date.now();
                    data.sites.sort((a, b) => b.updatedAt - a.updatedAt);
                    changed();
                    render();
                  }
                  function changed() {
                    $('status').textContent = 'Saving';
                    clearTimeout(saveTimer);
                    saveTimer = setTimeout(save, 150);
                  }
                  function makeSegment(label, field, choices, selected, site, keyIndex) {
                    const row = document.createElement('div');
                    row.className = 'field-row';
                    const name = document.createElement('span');
                    name.className = 'field-label';
                    name.textContent = label;
                    row.append(name);
                    const group = document.createElement('div');
                    group.className = 'segmented';
                    group.setAttribute('role', 'group');
                    group.setAttribute('aria-label', label);
                    choices.forEach(([value, text]) => {
                      const button = document.createElement('button');
                      button.type = 'button';
                      if (value === 'both') {
                        button.classList.add('both');
                        const resident = document.createElement('span');
                        resident.className = 'both-r';
                        resident.textContent = 'R';
                        resident.setAttribute('aria-hidden', 'true');
                        const nonresident = document.createElement('span');
                        nonresident.className = 'both-n';
                        nonresident.textContent = 'N';
                        nonresident.setAttribute('aria-hidden', 'true');
                        button.append(resident, nonresident);
                      } else {
                        button.textContent = text;
                      }
                      button.dataset.field = field;
                      button.dataset.value = value;
                      button.dataset.siteId = site.id;
                      button.dataset.keyIndex = String(keyIndex);
                      button.setAttribute('aria-pressed', String(selected === value));
                      button.setAttribute('aria-label', `''${label}: ''${value === 'none' || value === 'no' ? 'none' : value}`);
                      group.append(button);
                    });
                    row.append(group);
                    return row;
                  }
                  function makeKeyBlock(site, keyIndex) {
                    const credential = site.credentials[keyIndex];
                    const block = document.createElement('div');
                    block.className = 'key-block';
                    const title = document.createElement('div');
                    title.className = 'key-title';
                    title.textContent = data.keys[keyIndex];
                    block.append(title);
                    block.append(makeSegment('TOTP', 'totp', [['no', '—'], ['yes', 'T']], credential.totp ? 'yes' : 'no', site, keyIndex));
                    block.append(makeSegment('Passkey', 'passkey', [['none', '—'], ['resident', 'R'], ['nonresident', 'N'], ['both', 'R/N']], credential.passkey, site, keyIndex));
                    return block;
                  }
                  function isOutOfSync(site) {
                    const first = site.credentials[0];
                    return site.credentials.slice(1).some(credential =>
                      credential.totp !== first.totp || credential.passkey !== first.passkey
                    );
                  }
                  function render() {
                    [0, 1, 2].forEach(i => { $(`key''${i}`).value = data.keys[i]; });
                    $('outOfSyncOnly').setAttribute('aria-pressed', String(showOutOfSyncOnly));
                    const root = $('sites');
                    root.replaceChildren();
                    const visibleSites = showOutOfSyncOnly ? data.sites.filter(isOutOfSync) : data.sites;
                    if (visibleSites.length === 0) {
                      const empty = document.createElement('div');
                      empty.className = 'empty';
                      empty.textContent = data.sites.length === 0 ? 'No websites' : 'No out-of-sync websites';
                      root.append(empty);
                    }
                    visibleSites.forEach(site => {
                      const article = document.createElement('article');
                      article.className = 'site';
                      const top = document.createElement('div');
                      top.className = 'site-top';
                      const name = document.createElement('input');
                      name.className = 'site-name';
                      name.value = site.name;
                      name.setAttribute('aria-label', 'Website name');
                      name.addEventListener('change', () => {
                        site.name = name.value.trim() || 'Unnamed';
                        name.value = site.name;
                        touch(site);
                      });
                      const remove = document.createElement('button');
                      remove.type = 'button';
                      remove.className = 'remove';
                      remove.textContent = '×';
                      remove.setAttribute('aria-label', `Remove ''${site.name}`);
                      remove.addEventListener('click', () => {
                        data.sites = data.sites.filter(s => s.id !== site.id);
                        changed();
                        render();
                      });
                      top.append(name, remove);
                      const grid = document.createElement('div');
                      grid.className = 'key-grid';
                      [0, 1, 2].forEach(i => grid.append(makeKeyBlock(site, i)));
                      article.append(top, grid);
                      root.append(article);
                    });
                  }

                  $('sites').addEventListener('click', event => {
                    const button = event.target.closest('button[data-field]');
                    if (!button) return;
                    const site = data.sites.find(s => s.id === button.dataset.siteId);
                    if (!site) return;
                    const credential = site.credentials[Number(button.dataset.keyIndex)];
                    const value = button.dataset.value;
                    credential[button.dataset.field] = button.dataset.field === 'totp' ? value === 'yes' : value;
                    site.updatedAt = Date.now();
                    data.sites.sort((a, b) => b.updatedAt - a.updatedAt);
                    const group = button.parentElement;
                    group.querySelectorAll('button').forEach(item => item.setAttribute('aria-pressed', String(item === button)));
                    changed();
                    render();
                  });
                  $('sites').addEventListener('change', event => {
                    const control = event.target;
                    if (!control.dataset.field || control.dataset.field === 'totp' && control.type !== 'checkbox') return;
                    const site = data.sites.find(s => s.id === control.dataset.siteId);
                    if (!site) return;
                    const credential = site.credentials[Number(control.dataset.keyIndex)];
                    credential[control.dataset.field] = control.dataset.field === 'totp' ? control.checked : control.value;
                    changed();
                  });

                  [0, 1, 2].forEach(i => {
                    $(`key''${i}`).addEventListener('input', event => {
                      data.keys[i] = event.target.value.slice(0, 32);
                      document.querySelectorAll(`.key-block:nth-child(''${i + 1}) .key-title`).forEach(el => { el.textContent = data.keys[i] || `Key ''${i + 1}`; });
                      changed();
                    });
                  });
                  $('outOfSyncOnly').addEventListener('click', () => {
                    showOutOfSyncOnly = !showOutOfSyncOnly;
                    render();
                  });
                  $('addForm').addEventListener('submit', event => {
                    event.preventDefault();
                    const input = $('newSite');
                    const name = input.value.trim();
                    if (!name) return;
                    if (data.sites.some(s => s.name.toLowerCase() === name.toLowerCase())) {
                      input.setCustomValidity('Already listed');
                      input.reportValidity();
                      return;
                    }
                    input.setCustomValidity("");
                    data.sites.push({
                      id: makeId(), name,
                      credentials: [0, 1, 2].map(() => ({ totp: false, passkey: 'none' })),
                      updatedAt: Date.now()
                    });
                    data.sites.sort((a, b) => b.updatedAt - a.updatedAt);
                    input.value = "";
                    changed();
                    render();
                  });
                  $('newSite').addEventListener('input', event => event.target.setCustomValidity(""));

                  async function init() {
                    try {
                      const response = await fetch('/api/state', { cache: 'no-store' });
                      if (!response.ok) throw new Error('Load failed');
                      data = clean(await response.json());
                      $('status').textContent = 'Saved';
                    } catch (_) {
                      data = defaults();
                      $('status').textContent = 'Could not load';
                    }
                    render();
                  }
                  init();
                })();
              </script>
            </body>
            </html>
          '';

      server =
        pkgs.writeText "passkey-inventory.py"
          # python
          ''
            from contextlib import closing
            from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
            from pathlib import Path
            from urllib.parse import urlsplit
            import json
            import sqlite3

            HOST = "127.0.0.1"
            PORT = 14320
            DB_PATH = Path("/var/lib/passkey-inventory/inventory.sqlite3")
            HTML = Path("${html}").read_bytes()
            PASSKEY_TYPES = {"none", "resident", "nonresident", "both"}
            MAX_BODY = 1024 * 1024


            def default_state():
                return {"version": 3, "keys": ["Key 1", "Key 2", "Key 3"], "sites": []}


            def connect():
                db = sqlite3.connect(str(DB_PATH), timeout=5)
                db.execute("PRAGMA busy_timeout=5000")
                db.execute("PRAGMA synchronous=FULL")
                return db


            def initialize():
                with closing(connect()) as db:
                    db.execute("PRAGMA journal_mode=DELETE")
                    with db:
                        db.execute("""
                            CREATE TABLE IF NOT EXISTS inventory (
                                id INTEGER PRIMARY KEY CHECK (id = 1),
                                payload TEXT NOT NULL
                            )
                        """)


            def read_state():
                with closing(connect()) as db:
                    row = db.execute("SELECT payload FROM inventory WHERE id = 1").fetchone()
                return json.loads(row[0]) if row else default_state()


            def validate_state(value):
                if not isinstance(value, dict):
                    raise ValueError("Expected an object")

                keys = value.get("keys")
                sites = value.get("sites")
                if not isinstance(keys, list) or len(keys) != 3:
                    raise ValueError("Expected three key names")
                if any(not isinstance(key, str) or len(key) > 32 for key in keys):
                    raise ValueError("Invalid key name")
                if not isinstance(sites, list) or len(sites) > 1000:
                    raise ValueError("Invalid website list")

                clean_sites = []
                seen_ids = set()
                for site in sites:
                    if not isinstance(site, dict):
                        raise ValueError("Invalid website")
                    site_id = site.get("id")
                    name = site.get("name")
                    credentials = site.get("credentials")
                    if not isinstance(site_id, str) or not site_id or len(site_id) > 80:
                        raise ValueError("Invalid website id")
                    if site_id in seen_ids:
                        raise ValueError("Duplicate website id")
                    seen_ids.add(site_id)
                    if not isinstance(name, str) or not name.strip() or len(name) > 120:
                        raise ValueError("Invalid website name")
                    if not isinstance(credentials, list) or len(credentials) != 3:
                        raise ValueError("Expected three credential entries")

                    clean_credentials = []
                    for credential in credentials:
                        if not isinstance(credential, dict):
                            raise ValueError("Invalid credential entry")
                        totp = credential.get("totp")
                        passkey = credential.get("passkey")
                        if type(totp) is not bool or passkey not in PASSKEY_TYPES:
                            raise ValueError("Invalid credential state")
                        clean_credentials.append({"totp": totp, "passkey": passkey})

                    updated_at = site.get("updatedAt", 0)
                    if type(updated_at) is not int or updated_at < 0:
                        raise ValueError("Invalid update timestamp")
                    clean_sites.append({
                        "id": site_id,
                        "name": name.strip(),
                        "credentials": clean_credentials,
                        "updatedAt": updated_at,
                    })

                clean_sites.sort(key=lambda site: site["updatedAt"], reverse=True)
                return {"version": 3, "keys": keys, "sites": clean_sites}


            def write_state(state):
                payload = json.dumps(state, ensure_ascii=False, separators=(",", ":"))
                with closing(connect()) as db:
                    with db:
                        db.execute("""
                            INSERT INTO inventory (id, payload) VALUES (1, ?)
                            ON CONFLICT(id) DO UPDATE SET payload = excluded.payload
                        """, (payload,))


            class Handler(BaseHTTPRequestHandler):
                server_version = ""
                sys_version = ""

                def respond(self, status, content_type, body):
                    self.send_response(status)
                    self.send_header("Content-Type", content_type)
                    self.send_header("Content-Length", str(len(body)))
                    self.send_header("Cache-Control", "no-store")
                    self.send_header("X-Content-Type-Options", "nosniff")
                    self.send_header("Referrer-Policy", "no-referrer")
                    self.send_header("X-Frame-Options", "DENY")
                    self.send_header(
                        "Content-Security-Policy",
                        "default-src 'self'; style-src 'self' 'unsafe-inline'; "
                        "script-src 'self' 'unsafe-inline'; connect-src 'self'; "
                        "object-src 'none'; base-uri 'none'; frame-ancestors 'none'"
                    )
                    self.end_headers()
                    self.wfile.write(body)

                def json_response(self, status, value):
                    body = json.dumps(value, ensure_ascii=False).encode("utf-8")
                    self.respond(status, "application/json; charset=utf-8", body)

                def do_GET(self):
                    path = urlsplit(self.path).path
                    if path in ("/", "/index.html"):
                        self.respond(200, "text/html; charset=utf-8", HTML)
                    elif path == "/api/state":
                        self.json_response(200, read_state())
                    else:
                        self.json_response(404, {"error": "Not found"})

                def do_PUT(self):
                    if urlsplit(self.path).path != "/api/state":
                        self.json_response(404, {"error": "Not found"})
                        return

                    try:
                        length = int(self.headers.get("Content-Length", "0"))
                        if length <= 0 or length > MAX_BODY:
                            raise ValueError("Invalid request size")
                        state = validate_state(json.loads(self.rfile.read(length)))
                        write_state(state)
                    except (ValueError, TypeError, json.JSONDecodeError) as error:
                        self.json_response(400, {"error": str(error)})
                        return
                    except sqlite3.Error:
                        self.json_response(503, {"error": "Database unavailable"})
                        return

                    self.json_response(200, {"ok": True})

                def log_message(self, _format, *_args):
                    pass


            if __name__ == "__main__":
                initialize()
                server = ThreadingHTTPServer((HOST, PORT), Handler)
                server.daemon_threads = True
                server.serve_forever()
          '';
    in
    {
      me.services.passkeys = {
        subdomain = "passkeys";
        inherit port;
        sso = true;
      };

      systemd.services.passkey-inventory = {
        description = "Passkey inventory";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        unitConfig.RequiresMountsFor = stateDir;

        serviceConfig = {
          Type = "simple";
          User = "nobody";
          Group = "nogroup";
          ExecStart = "${pkgs.python3}/bin/python ${server}";
          Restart = "on-failure";
          RestartSec = 2;
          StateDirectory = "passkey-inventory";
          StateDirectoryMode = "0700";
          UMask = "0077";
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          ReadWritePaths = [ stateDir ];
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_UNIX"
          ];
        };
      };

      persist.directories = [
        {
          directory = stateDir;
          user = "nobody";
          group = "nogroup";
          mode = "0700";
        }
      ];
    };
}
