{
  lib,
  pkgs,
  coreutils ? pkgs.coreutils,
  findutils ? pkgs.findutils,
  gnused ? pkgs.gnused,
  gawk ? pkgs.gawk,
  gnugrep ? pkgs.gnugrep,
  jq ? pkgs.jq,
  yubikey-manager ? pkgs.yubikey-manager,
  age-plugin-yubikey ? pkgs.age-plugin-yubikey,
  git ? pkgs.git,
  vaultixManifest,
  vaultixBin,
}:
let
  toolsBinPath = lib.makeBinPath [
    coreutils
    findutils
    gnused
    gawk
    gnugrep
    jq
    yubikey-manager
    age-plugin-yubikey
    git
  ];
in
pkgs.writeShellScriptBin "vaultix-renc" ''
  set -euo pipefail
  export PATH="${toolsBinPath}:$PATH"

  MANIFEST="${vaultixManifest}"
  VAULTIX_BIN="${vaultixBin}"

  usage() {
    echo "Usage: vaultix-renc [file]" >&2
    echo "" >&2
    echo "Re-encrypts all secrets for all hosts into the region secret cache." >&2
    echo "If <file> is given, only hosts consuming that secret file are updated." >&2
    exit "''${1:-1}"
  }

  if [ $# -ge 1 ] && { [ "$1" = "-h" ] || [ "$1" = "--help" ]; }; then
    usage 0
  fi

  FLAKE_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
  cd "$FLAKE_ROOT"

  IDENTITIES_DIR=$(jq -r '.identitiesDir' "$MANIFEST")
  CACHE_DIR=$(jq -r '.cacheDir' "$MANIFEST")

  filter_file=""
  if [ $# -ge 1 ]; then
    filter_file=$(basename "$1")
  fi

  if [ ! -d "$IDENTITIES_DIR" ]; then
    echo "Error: Identities directory '$IDENTITIES_DIR' does not exist." >&2
    exit 1
  fi

  mapfile -t id_files < <(find "$IDENTITIES_DIR" -maxdepth 1 -name "*.txt" | sort)
  if [ ''${#id_files[@]} -eq 0 ]; then
    echo "Error: No identity files found in $IDENTITIES_DIR" >&2
    exit 1
  fi

  active_id="''${id_files[0]}"
  connected_serials=$(ykman list 2>/dev/null | awk '{print $NF}' || true)

  if [ -n "$connected_serials" ]; then
    for idf in "''${id_files[@]}"; do
      for ser in $connected_serials; do
        if grep -q "Serial:[[:space:]]*$ser" "$idf" 2>/dev/null; then
          active_id="$idf"
          break 2
        fi
      done
    done
  fi

  if [ -n "$filter_file" ]; then
    mapfile -t host_profiles < <(jq -r --arg f "$filter_file" \
      '.hosts[] | select(.secretFiles | index($f)) | .profile' "$MANIFEST")
    mapfile -t host_names < <(jq -r --arg f "$filter_file" \
      '.hosts[] | select(.secretFiles | index($f)) | .hostName' "$MANIFEST")
  else
    mapfile -t host_profiles < <(jq -r '.hosts[].profile' "$MANIFEST")
    mapfile -t host_names < <(jq -r '.hosts[].hostName' "$MANIFEST")
  fi

  if [ ''${#host_profiles[@]} -eq 0 ]; then
    if [ -n "$filter_file" ]; then
      echo "==> No hosts consume secret '$filter_file'. Skipping."
    else
      echo "==> No hosts found. Skipping."
    fi
    exit 0
  fi

  profile_args=()
  for p in "''${host_profiles[@]}"; do
    profile_args+=(--profile "$p")
  done

  echo "==> Re-encrypting secrets for hosts (''${host_names[*]}) using identity '$active_id'..."
  "$VAULTIX_BIN" "''${profile_args[@]}" renc --identity "$active_id" --cache "$CACHE_DIR"
  echo "==> Cache updated in $CACHE_DIR."
''
