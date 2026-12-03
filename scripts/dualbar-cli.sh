#!/usr/bin/env bash
# Dualbar CLI helper: launch or inspect isolated Claude desktop app instances from Terminal.
#
# Usage:
#   ./scripts/dualbar-cli.sh                # Launch default example profiles ("personal", "work")
#   ./scripts/dualbar-cli.sh personal       # Launch one or more named profiles
#   ./scripts/dualbar-cli.sh --status       # Show running Claude main processes
#   ./scripts/dualbar-cli.sh --quit         # Send SIGTERM to running custom profile instances

set -euo pipefail

readonly APP_NAME="Claude"
readonly PROFILES_ROOT="$HOME/Library/Application Support/Claude-Profiles"
readonly DEFAULT_PROFILES=("personal" "work")

usage() {
  cat <<EOF
Usage: $(basename "$0") [options] [profile-name ...]

Options:
  --status    List running Claude.app main processes and their profile folders
  --quit      Gracefully stop running custom profile instances
  -h, --help  Show this help message

Examples:
  $(basename "$0")                 # Launch profiles: personal, work
  $(basename "$0") personal        # Launch only personal
  $(basename "$0") --status        # Inspect running instances
EOF
}

ensure_claude_installed() {
  if ! open -Ra "$APP_NAME" 2>/dev/null; then
    echo "Error: '$APP_NAME.app' was not found in /Applications or ~/Applications." >&2
    exit 1
  fi
}

# Return the PID of a running main Claude process using the exact profile directory, if any.
# Matches only `Claude.app/Contents/MacOS/Claude` and excludes helpers (`Contents/Helpers/*`, `--type=*`).
find_profile_pid() {
  local target_flag="--user-data-dir=$1"
  ps -axww -o pid=,command= | awk -v bin="/Claude.app/Contents/MacOS/Claude" -v flag="$target_flag" '
    index($0, bin) > 0 && index($0, " --type=") == 0 {
      pos = index($0, flag)
      if (pos > 0) {
        after = substr($0, pos + length(flag), 1)
        if (after == "" || after == " ") {
          print $1
          exit
        }
      }
    }
  '
}

show_status() {
  echo "Profile root: $PROFILES_ROOT"
  echo ""
  local rows
  rows="$(ps -axww -o pid=,command= | awk -v bin="/Claude.app/Contents/MacOS/Claude" '
    index($0, bin) > 0 && index($0, " --type=") == 0 { print $0 }
  ')"

  if [[ -z "$rows" ]]; then
    echo "No running Claude.app instances found."
    return 0
  fi

  echo "Running Claude.app main instances:"
  while IFS= read -r line; do
    local pid
    pid="$(awk '{print $1}' <<<"$line")"
    if [[ "$line" == *"--user-data-dir="* ]]; then
      local dir="${line#*--user-data-dir=}"
      echo "  PID $pid  ->  $dir"
    else
      echo "  PID $pid  ->  (default ~/Library/Application Support/Claude)"
    fi
  done <<<"$rows"
}

quit_profile_instances() {
  local pids
  pids="$(ps -axww -o pid=,command= | awk -v bin="/Claude.app/Contents/MacOS/Claude" -v root="--user-data-dir=$PROFILES_ROOT/" '
    index($0, bin) > 0 && index($0, " --type=") == 0 && index($0, root) > 0 { print $1 }
  ')"

  if [[ -z "$pids" ]]; then
    echo "No running custom profile instances found."
    return 0
  fi

  while IFS= read -r pid; do
    [[ -z "$pid" ]] && continue
    echo "Stopping profile instance (PID $pid)..."
    kill -TERM "$pid" 2>/dev/null || true
  done <<<"$pids"
}

validate_profile_name() {
  local name="$1"
  if [[ ! "$name" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "Error: Invalid profile name '$name'. Use letters, numbers, hyphens, underscores, or dots." >&2
    exit 1
  fi
}

launch_profile() {
  local name="$1"
  validate_profile_name "$name"

  local profile_dir="$PROFILES_ROOT/$name"

  mkdir -p "$profile_dir"
  chmod 700 "$PROFILES_ROOT" "$profile_dir"

  local existing_pid
  existing_pid="$(find_profile_pid "$profile_dir")"
  if [[ -n "$existing_pid" ]]; then
    echo "[running] '$name' is already open (PID $existing_pid) -> $profile_dir"
    return 0
  fi

  echo "[launch]  '$name' -> $profile_dir"
  open -n -a "$APP_NAME" --args "--user-data-dir=$profile_dir"
}

main() {
  case "${1:-}" in
    -h|--help)
      usage
      exit 0
      ;;
    --status)
      show_status
      exit 0
      ;;
    --quit)
      quit_profile_instances
      exit 0
      ;;
    --*)
      echo "Error: Unknown option '$1'." >&2
      usage >&2
      exit 1
      ;;
  esac

  ensure_claude_installed

  local profiles=()
  if [[ $# -eq 0 ]]; then
    profiles=("${DEFAULT_PROFILES[@]}")
  else
    profiles=("$@")
  fi

  local count=${#profiles[@]}
  local i=0
  for profile in "${profiles[@]}"; do
    launch_profile "$profile"
    i=$((i + 1))
    if [[ $i -lt $count ]]; then
      sleep 1
    fi
  done

  echo ""
  echo "Done. Run '$0 --status' to verify running PIDs."
}

main "$@"
