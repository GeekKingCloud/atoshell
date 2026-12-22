#!/usr/bin/env bash
# uninstall.sh — atoshell uninstaller
#
# Usage:
#   atoshell uninstall
#
# Aliases: nuku, purge

# ── Setup ─────────────────────────────────────────────────────────────────────
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/funcs/helpers.sh"

INSTALL_DIR="$HOME/atoshell"
BIN_DIR="$HOME/.local/bin"

_is_package_install() {
  [[ -f "$ATOSHELL_DIR/package.json" && ! -d "$ATOSHELL_DIR/.git" ]]
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h) _show_help "${BASH_SOURCE[0]}"; exit 0 ;;
    *)
      if [[ "$1" == -* ]]; then
        printf 'Error: unknown option "%s".\n' "$(_terminal_safe_line "$1")" >&2
      else
        printf 'Error: unexpected argument "%s".\n' "$(_terminal_safe_line "$1")" >&2
      fi
      exit 1 ;;
  esac
done

printf '\n'
printf '+--------------------------------------------------+\n'
printf '|          atoshell — uninstall                    |\n'
printf '+--------------------------------------------------+\n'
printf '\n'

if _is_package_install; then
  printf '  This looks like a package-manager install.\n'
  printf '  Remove it with one of:\n\n'
  printf '    bun remove -g atoshell\n'
  printf '    npm uninstall -g atoshell\n\n'
  printf '  Your .atoshell/ project folders are untouched.\n\n'
  exit 0
fi

# ── Remove bin entries ────────────────────────────────────────────────────────
for _bin in atoshell ato atoshell.cmd ato.cmd; do
  _path="$BIN_DIR/$_bin"
  if [[ -f $_path && ! -L $_path ]] && grep -q 'atoshell\.sh' "$_path"; then
    rm "$_path"
    printf '  [REMOVED]  %s/%s\n' "$BIN_DIR" "$_bin"
  elif [[ -e $_path || -L $_path ]]; then
    printf '  [KEPT]     %s/%s (not an atoshell launcher)\n' "$BIN_DIR" "$_bin"
  else
    printf '  [SKIPPED]  %s/%s (not found)\n' "$BIN_DIR" "$_bin"
  fi
done

# ── Remove directory ──────────────────────────────────────────────────────────
# Optional
if [[ -d "$INSTALL_DIR" ]]; then
  printf '\n  Remove install directory %s? [y/N] ' "$INSTALL_DIR"
  if _stdin_is_tty; then
    _tty_read ans '' 'n'
  else
    ans="n"
  fi
  printf '\n'
  if [[ "${ans,,}" == "y" ]]; then
    rm -rf "$INSTALL_DIR"
    printf '  [REMOVED]  %s\n' "$INSTALL_DIR"
  else
    printf '  [KEPT]     %s\n' "$INSTALL_DIR"
  fi
fi

printf '\n  atoshell uninstalled.\n'
printf '  Your .atoshell/ project folders are untouched.\n\n'
