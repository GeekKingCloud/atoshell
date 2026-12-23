#!/usr/bin/env bash
# atoshell — Terminal ticket tracker

set -euo pipefail

ATOSHELL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ATOSHELL_DIR/funcs/helpers.sh"

print_version() {
  local version=''
  IFS= read -r version < "$ATOSHELL_DIR/VERSION"
  printf 'atoshell %s\n' "$version"
}

show_menu() {
  if ! _stdin_is_tty; then
    printf 'Error: a command is required in non-interactive mode.\n' >&2
    printf 'Run "atoshell help" for available commands.\n' >&2
    exit 1
  fi
  printf '\n'
  printf '+--------------------------------------------------+\n'
  printf '|            atoshell — Menu                       |\n'
  printf '+--------------------------------------------------+\n'
  printf '\n'
  _print_menu_rows
  printf '\n'
  local choice
  _tty_read choice 'Choose a command [0-13]: '
  printf '\n'
  case "$choice" in
    0|init|kido|boot)          CMD="init"       ;;
    1|add|tasu|fab|new|open)   CMD="add"        ;;
    2|show|yomu|read)          CMD="show"       ;;
    3|edit|henshu|mod)         CMD="edit"       ;;
    4|delete|kesu|wipe)        CMD="delete"     ;;
    5|list|rekki|draw)         CMD="list"       ;;
    6|move|ido|shift)          CMD="move"       ;;
    7|take|toru|snatch|grab)   CMD="take"       ;;
    8|comment|kaku|mark|note)  CMD="comment"    ;;
    9|search|hiku|crawl|find)  CMD="search"     ;;
   10|update|noru|patch)       CMD="update"     ;;
   11|uninstall|nuku|purge)    CMD="uninstall"  ;;
   12|install)                 CMD="install"    ;;
   13|version)                 CMD="version"    ;;
    *)
      printf 'Error: unknown choice: %s\n' "$(_terminal_safe_line "$choice")" >&2
      exit 1
      ;;
  esac
}

export ATOSHELL_QUIET="${ATOSHELL_QUIET:-0}"
_remaining=()
for _arg in "$@"; do
  case "$_arg" in
    --quiet|-q) ATOSHELL_QUIET=1 ;;
    *)          _remaining+=("$_arg") ;;
  esac
done
set -- "${_remaining[@]+"${_remaining[@]}"}"

CMD="${1:-}"
shift || true

case "$CMD" in
  install)                 CMD="install"    ;;
  uninstall|nuku|purge)    CMD="uninstall"  ;;
  init|kido|boot)          CMD="init"       ;;
  update|noru|patch)       CMD="update"     ;;
  add|tasu|fab|new|open)   CMD="add"        ;;
  show|yomu|read)          CMD="show"       ;;
  edit|henshu|mod)         CMD="edit"       ;;
  delete|kesu|wipe)        CMD="delete"     ;;
  move|ido|shift)          CMD="move"       ;;
  take|toru|snatch|grab)   CMD="take"       ;;
  comment|kaku|mark|note)  CMD="comment"    ;;
  list|rekki|draw)         CMD="list"       ;;
  search|hiku|crawl|find)  CMD="search"     ;;
  help|--help|-h)
    _show_help atoshell
    exit 0
    ;;
  version|--version|-v)
    print_version
    exit 0
    ;;
  "")
    show_menu
    ;;
  *)
    printf 'Error: unknown command: %s\n' "$(_terminal_safe_line "$CMD")" >&2
    printf 'Run "atoshell help" for available commands.\n' >&2
    exit 1
    ;;
esac

case "${1:-}" in
  --help|-h) _show_help "$CMD"; exit 0 ;;
  board|baord)
    if [[ "$CMD" == show && ( ${2:-} == --help || ${2:-} == -h ) ]]; then
      _show_help show
      exit 0
    fi ;;
esac
exec "$BASH" "$ATOSHELL_DIR/${CMD}.sh" "$@"
