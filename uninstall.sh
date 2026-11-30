#!/usr/bin/env bash
# macOS & Linux Uninstaller for Antigravity Desktop Notifier
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
CLI_BIN="$DIR/bin/agy-notify"
PACKAGED_BIN="$DIR/agy-notify"
LOCAL_BIN="$HOME/.local/bin"
CONFIG_DIR="$HOME/.config/antigravity-notifier"
FALLBACK_CONFIG_DIR="$DIR/.config"
GLOBAL_HOOKS_FILE="$HOME/.gemini/config/hooks.json"

KEEP_CONFIG=0
WORKSPACE_DIR="$PWD"
HAS_WORKSPACE_ARG=0

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Uninstall Antigravity Desktop Notifier hooks, CLI symlink, and local state.

Options:
  --keep-config        Preserve configuration, logs, and history in ~/.config/antigravity-notifier
  --workspace [PATH]   Also remove workspace-local hooks from PATH/.agents/hooks.json (default: current directory)
  -h, --help           Show this help message and exit
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --keep-config)
            KEEP_CONFIG=1
            ;;
        --workspace)
            HAS_WORKSPACE_ARG=1
            if [ -n "${2:-}" ] && [ "${2#-}" = "$2" ]; then
                WORKSPACE_DIR="$2"
                shift
            fi
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "[ERROR] Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

OS="$(uname -s)"
echo "=========================================================="
echo "Uninstalling Antigravity Desktop Notifier ($OS)"
echo "=========================================================="

run_cli_uninstall() {
    local extra_flag="${1:-}"
    if [ -x "$PACKAGED_BIN" ]; then
        if [ -n "$extra_flag" ]; then
            "$PACKAGED_BIN" uninstall "$extra_flag"
        else
            "$PACKAGED_BIN" uninstall
        fi
        return 0
    fi
    if [ -f "$CLI_BIN" ] && command -v python3 >/dev/null 2>&1; then
        if [ -n "$extra_flag" ]; then
            python3 "$CLI_BIN" uninstall "$extra_flag"
        else
            python3 "$CLI_BIN" uninstall
        fi
        return 0
    fi
    return 1
}

remove_hook_fallback() {
    local hooks_file="$1"
    if [ ! -f "$hooks_file" ]; then
        echo "$hooks_file does not exist. Nothing to uninstall."
        return 0
    fi
    if command -v python3 >/dev/null 2>&1; then
        python3 - "$hooks_file" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
data = json.loads(path.read_text(encoding="utf-8"))
if isinstance(data, dict) and "antigravity-notifier" in data:
    del data["antigravity-notifier"]
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(f"Successfully removed antigravity-notifier from {path}.")
else:
    print(f"antigravity-notifier was not found in {path}.")
PY
    else
        echo "[WARN] Could not remove hook automatically from $hooks_file (python3 not found)."
    fi
}

# 1. Remove global lifecycle hook
echo ""
echo "[INFO] Removing Antigravity global lifecycle hooks..."
if ! run_cli_uninstall; then
    remove_hook_fallback "$GLOBAL_HOOKS_FILE"
fi

# 2. Remove workspace-local hook if requested or present
WS_HOOKS_FILE="$WORKSPACE_DIR/.agents/hooks.json"
if [ "$HAS_WORKSPACE_ARG" -eq 1 ] || [ -f "$WS_HOOKS_FILE" ]; then
    echo ""
    echo "[INFO] Checking workspace hooks at $WS_HOOKS_FILE..."
    if [ -d "$WORKSPACE_DIR" ]; then
        if ! (cd "$WORKSPACE_DIR" && run_cli_uninstall --workspace); then
            remove_hook_fallback "$WS_HOOKS_FILE"
        fi
    else
        echo "[WARN] Workspace directory not found: $WORKSPACE_DIR"
    fi
fi

# 3. Stop any running transcript watcher processes
if command -v pgrep >/dev/null 2>&1; then
    WATCHER_PIDS="$(pgrep -f "agy-notify watch" || true)"
    if [ -n "$WATCHER_PIDS" ]; then
        echo ""
        echo "[INFO] Stopping running transcript watcher process(es)..."
        for pid in $WATCHER_PIDS; do
            kill "$pid" 2>/dev/null || true
        done
        echo "[OK] Stopped watcher process(es)."
    fi
fi

# 4. Remove CLI symlink / wrapper from ~/.local/bin
echo ""
echo "[INFO] Removing CLI symlink..."
SYMLINK_PATH="$LOCAL_BIN/agy-notify"
if [ -L "$SYMLINK_PATH" ] || [ -e "$SYMLINK_PATH" ]; then
    rm -f "$SYMLINK_PATH"
    echo "[OK] Removed $SYMLINK_PATH"
else
    echo "[INFO] Not found: $SYMLINK_PATH (already removed)"
fi

# 5. Remove configuration, logs, and history unless --keep-config is set
echo ""
if [ "$KEEP_CONFIG" -eq 1 ]; then
    echo "[INFO] Preserving configuration and logs in $CONFIG_DIR (--keep-config)."
else
    echo "[INFO] Removing configuration, logs, and audit history..."
    removed_any_cfg=0
    for cfg_dir in "$CONFIG_DIR" "$FALLBACK_CONFIG_DIR"; do
        if [ -d "$cfg_dir" ]; then
            rm -rf "$cfg_dir"
            echo "[OK] Removed $cfg_dir"
            removed_any_cfg=1
        fi
    done
    if [ "$removed_any_cfg" -eq 0 ]; then
        echo "[INFO] No configuration directory found (already removed)."
    fi
fi

# 6. Clean up temporary cooldown cache and macOS notification payload files
echo ""
echo "[INFO] Cleaning up temporary runtime files..."
removed_tmp=0
TMP_ROOT="${TMPDIR:-/tmp}"
TMP_ROOT="${TMP_ROOT%/}"

clean_tmp_dir() {
    local base="$1"
    [ -d "$base" ] || return 0
    for item in "$base/.agy_notifier_last_notification" "$base/agy_notify_payload.txt" "$base"/agy_payload_*.txt; do
        if [ -e "$item" ]; then
            rm -f "$item"
            removed_tmp=$((removed_tmp + 1))
        fi
    done
}

clean_tmp_dir "$TMP_ROOT"
if [ "$TMP_ROOT" != "/tmp" ]; then
    clean_tmp_dir "/tmp"
fi
echo "[OK] Removed $removed_tmp temporary file(s)."

if [ -f "${GLOBAL_HOOKS_FILE}.bak" ]; then
    echo ""
    echo "[INFO] Backup hooks file preserved at ${GLOBAL_HOOKS_FILE}.bak"
fi

echo ""
echo "=========================================================="
echo "Uninstallation complete. Antigravity lifecycle"
echo "notifications have been removed."
echo "You may delete '$DIR' if you no longer need the source."
echo "=========================================================="
