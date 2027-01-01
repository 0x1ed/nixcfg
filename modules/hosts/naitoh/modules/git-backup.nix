{
  hosts = [ "naitoh" ];

  nixos =
    {
      pkgs,
      config,
      ...
    }:
    {
      me.hostSecrets."codeberg/id" = { };
      me.hostSecrets."codeberg/token" = { };

      me.hostSecrets."github/id" = { };
      me.hostSecrets."github/token" = { };

      systemd.services.git-backup = {
        path = with pkgs; [
          git
          coreutils
          curl
          jq
          openssh
        ];
        script =
          # bash
          ''
            set -euo pipefail

            backup_dir="/data/main/backups/git"
            mkdir -p "$backup_dir"

            codeberg_token="$(< '${config.sops.secrets."codeberg/token".path}')"
            github_token="$(< '${config.sops.secrets."github/token".path}')"

            export GIT_SSH_COMMAND="ssh \
              -i '${config.sops.secrets."codeberg/id".path}' \
              -i '${config.sops.secrets."github/id".path}' \
              -o IdentitiesOnly=yes \
              -o BatchMode=yes \
              -o StrictHostKeyChecking=yes"

            list_codeberg_repos() {
              local page=1 response count

              while true; do
                response="$(curl -fsS \
                  -H "Authorization: token $codeberg_token" \
                  "https://codeberg.org/api/v1/user/repos?limit=50&page=$page")"

                count="$(jq -er \
                  'if type == "array" then length else error("Unexpected API response") end' \
                  <<< "$response")"

                jq -r '.[].ssh_url' <<< "$response"

                if (( count < 50 )); then
                  break
                fi

                page=$((page + 1))
              done
            }

            list_github_repos() {
              local page=1 response count

              while true; do
                response="$(curl -fsS \
                  -H "Accept: application/vnd.github+json" \
                  -H "Authorization: Bearer $github_token" \
                  "https://api.github.com/user/repos?visibility=all&affiliation=owner&per_page=100&page=$page")"

                count="$(jq -er \
                  'if type == "array" then length else error("Unexpected API response") end' \
                  <<< "$response")"

                jq -r '.[].ssh_url' <<< "$response"

                if (( count < 100 )); then
                  break
                fi

                page=$((page + 1))
              done
            }

            backup_repos() {
              local host="$1"
              local repos="$2"
              local repo repo_name repo_dir

              mkdir -p "$backup_dir/$host"

              while IFS= read -r repo; do
                [[ -n "$repo" ]] || continue

                repo_name="$(basename "$repo" .git)"
                repo_dir="$backup_dir/$host/$repo_name"

                if [[ -d "$repo_dir" ]]; then
                  git -C "$repo_dir" remote set-url origin "$repo"
                  git -C "$repo_dir" fetch --all --prune
                else
                  git clone --bare "$repo" "$repo_dir"
                fi
              done <<< "$repos"
            }

            codeberg_repos="$(list_codeberg_repos)"
            github_repos="$(list_github_repos)"

            backup_repos codeberg "$codeberg_repos"
            backup_repos github "$github_repos"
          '';

        serviceConfig.Type = "oneshot";
      };

      systemd.timers.git-backup = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "weekly";
          Persistent = true;
        };
      };
    };
}
