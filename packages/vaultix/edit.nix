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
  fzf ? pkgs.fzf,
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
    fzf
    age-plugin-yubikey
    git
  ];
in
pkgs.writeShellScriptBin "vaultix-edit" ''
  set -euo pipefail
  export PATH="${toolsBinPath}:$PATH"

  MANIFEST="${vaultixManifest}"
  VAULTIX_BIN="${vaultixBin}"

  ORIG_PWD="$PWD"
  FLAKE_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)

  usage() {
    echo "Usage: vaultix-edit <file> [--stdin] [--no-renc]" >&2
    echo "       echo \"secret\" | vaultix-edit <file>" >&2
    echo "       vaultix-edit          # interactive file selection" >&2
    echo "" >&2
    echo "<file> is a path relative to the flake root (e.g. region/users/<user>/secrets/shadow.age)" >&2
    echo "or a bare file name searched under the region directory." >&2
    exit "''${1:-1}"
  }

  no_renc=false
  stdin_flag=false
  raw_args=()
  for a in "$@"; do
    if [ "$a" = "-h" ] || [ "$a" = "--help" ]; then
      usage 0
    elif [ "$a" = "--no-renc" ]; then
      no_renc=true
    elif [ "$a" = "--stdin" ] || [ "$a" = "-" ]; then
      stdin_flag=true
    else
      raw_args+=("$a")
    fi
  done

  from_stdin=false
  if [ "$stdin_flag" = true ] || [ ! -t 0 ]; then
    from_stdin=true
  fi

  tmp_dir=$(mktemp -d)
  cleanup() {
    rm -rf "$tmp_dir"
  }
  trap cleanup EXIT

  if [ "$from_stdin" = true ]; then
    stdin_tmp="$tmp_dir/stdin_content"
    cat > "$stdin_tmp"
  fi

  file=""
  if [ ''${#raw_args[@]} -ge 1 ]; then
    file="''${raw_args[0]}"
  fi

  if [ "$from_stdin" = true ] && [ -z "$file" ]; then
    echo "Error: Cannot write stdin without specifying a target file." >&2
    echo "" >&2
    usage 1
  fi

  cd "$FLAKE_ROOT"

  REGION_DIR=$(jq -r '.regionDir' "$MANIFEST")
  IDENTITIES_DIR=$(jq -r '.identitiesDir' "$MANIFEST")
  CACHE_DIR=$(jq -r '.cacheDir' "$MANIFEST")

  # Interactive file selection if file is omitted
  if [ -z "$file" ]; then
    if [ -t 0 ] && command -v fzf >/dev/null 2>&1; then
      file=$(find "$REGION_DIR" -type f -name "*.age" 2>/dev/null | fzf --prompt="Select secret to edit: " || true)
      if [ -z "$file" ]; then
        echo "No secret selected." >&2
        exit 0
      fi
    else
      echo "Error: No secret file specified." >&2
      echo "" >&2
      echo "Available secret files:" >&2
      find "$REGION_DIR" -type f -name "*.age" 2>/dev/null | sed 's/^/  - /' >&2
      echo "" >&2
      usage 1
    fi
  fi

  # If file was passed as relative path in caller's PWD, convert to relative to FLAKE_ROOT
  if [ -f "$ORIG_PWD/$file" ]; then
    file=$(realpath --relative-to="$FLAKE_ROOT" "$ORIG_PWD/$file")
  fi

  # Resolve bare file names under the region directory
  if [ ! -f "$file" ]; then
    if [ -f "$REGION_DIR/$file" ]; then
      file="$REGION_DIR/$file"
    else
      mapfile -t found < <(find "$REGION_DIR" -type f -name "$(basename "$file")" 2>/dev/null || true)
      if [ ''${#found[@]} -eq 1 ]; then
        file="''${found[0]}"
      elif [ ''${#found[@]} -gt 1 ]; then
        echo "Error: Multiple files named '$(basename "$file")' found in $REGION_DIR:" >&2
        for f in "''${found[@]}"; do
          echo "  - $f" >&2
        done
        echo "Please specify the full relative path." >&2
        exit 1
      fi
    fi
  fi

  if [ ! -f "$file" ]; then
    mkdir -p "$(dirname "$file")"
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

  recipient_args=()
  for idf in "''${id_files[@]}"; do
    recip=$(grep -E '^[#[:space:]]*Recipient:' "$idf" 2>/dev/null | head -n 1 | awk '{print $NF}')
    if [ -n "$recip" ]; then
      recipient_args+=(--recipient "$recip")
    fi
  done

  pre_hash=""
  if [ -f "$file" ]; then
    pre_hash=$(sha256sum "$file" | awk '{print $1}')
  fi

  if [ "$from_stdin" = true ]; then
    writer="$tmp_dir/writer.sh"
    cat << 'EOF' > "$writer"
  #!/usr/bin/env bash
  cat "$STDIN_TMP_FILE" > "$1"
  EOF
    chmod +x "$writer"

    export STDIN_TMP_FILE="$stdin_tmp"
    export VISUAL="$writer"
    export EDITOR="$writer"

    echo "==> Encrypting stdin to $file using identity $active_id..."
  else
    echo "==> Editing $file using identity $active_id..."
  fi

  "$VAULTIX_BIN" edit --identity "$active_id" "''${recipient_args[@]}" "$file"

  post_hash=""
  if [ -f "$file" ]; then
    post_hash=$(sha256sum "$file" | awk '{print $1}')
  fi

  if [ "$no_renc" = false ] && [ -f "$file" ] && [ "$pre_hash" != "$post_hash" ]; then
    fname=$(basename "$file")
    mapfile -t host_profiles < <(jq -r --arg f "$fname" \
      '.hosts[] | select(.secretFiles | index($f)) | .profile' "$MANIFEST")
    mapfile -t host_names < <(jq -r --arg f "$fname" \
      '.hosts[] | select(.secretFiles | index($f)) | .hostName' "$MANIFEST")

    if [ ''${#host_profiles[@]} -gt 0 ]; then
      echo "==> Secret changed. Re-encrypting for hosts (''${host_names[*]}) using identity '$active_id'..."
      profile_args=()
      for p in "''${host_profiles[@]}"; do
        profile_args+=(--profile "$p")
      done
      "$VAULTIX_BIN" "''${profile_args[@]}" renc --identity "$active_id" --cache "$CACHE_DIR"
      echo "==> Cache updated successfully."
    fi
  fi
''
