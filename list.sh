#!/usr/bin/env bash
# list.sh — List tickets with optional filters

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/funcs/helpers.sh"
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/funcs/algorithms.sh"
json=false
_cli_json_requested "$@" && json=true
_setup_readonly

type="" priority="" size="" status="" disciplines="" acct=""
scope="active"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h) _show_help "${BASH_SOURCE[0]}"; exit 0 ;;
    queue)
      scope="active"
      shift ;;
    backlog|bl|1)
      scope="backlog"
      shift ;;
    ready|rd|2)
      scope="ready"
      shift ;;
    in-progress|ip|3)
      scope="in-progress"
      shift ;;
    done|4)
      scope="done"
      shift ;;
    blockers|deps)
      scope="blockers"
      shift ;;
    --type|--kind|-t)
      [[ $# -lt 2 ]] && _cli_missing_value "$json" "--type"
      type="$(_resolve_type_filter "$2" "$json")" || exit 1
      shift 2 ;;
    --priority|-p)
      [[ $# -lt 2 ]] && _cli_missing_value "$json" "--priority"
      priority="$(_resolve_priority_filter "$2" "$json")" || exit 1
      shift 2 ;;
    --size|-s)
      [[ $# -lt 2 ]] && _cli_missing_value "$json" "--size"
      size="$(_resolve_size_filter "$2" "$json")" || exit 1
      shift 2 ;;
    --status|-S)
      shift
      [[ $# -eq 0 ]] && _cli_missing_value "$json" "--status"
      _sraw=""
      while [[ $# -gt 0 && "$1" != -* ]]; do
        _sraw="${_sraw:+$_sraw }$1"; shift
      done
      status="$(_resolve_status "$_sraw" "$json")" || exit 1 ;;
    --disciplines|--discipline|--dis|-d)
      [[ $# -lt 2 ]] && _cli_missing_value "$json" "--disciplines"
      _resolve_discs "$2" "$json"
      shift 2 ;;
    --accountable|--assign|-a)
      [[ $# -lt 2 ]] && _cli_missing_value "$json" "--accountable"
      [[ -z "$2" ]] && _cli_missing_value "$json" "--accountable"
      _u="$2"
      [[ "$_u" == "me" ]]    && _u="$USERNAME"
      [[ "$_u" == "agent" ]] && _u="[agent]"
      acct="$_u"
      shift 2 ;;
    --mine|--me|-M)
      acct="$USERNAME"
      shift ;;
    --agent|-A)
      acct="[agent]"
      shift ;;
    --json|-j)
      json=true
      shift ;;
    *)
      if [[ "$1" == -* ]]; then
        _cli_error "$json" "UNKNOWN_OPTION" "unknown option \"$1\"." "option" "$1"
      fi
      scope="$1"
      shift ;;
  esac
done

if [[ -n "$scope" ]]; then
  case "$scope" in
    active|backlog|done|ready|in-progress|blockers) ;;
    *)
      _cli_error "$json" "UNEXPECTED_ARGUMENT" "unknown list scope \"$scope\"." "got" "$scope" ;;
  esac
fi

if [[ -n "$status" ]]; then
  case "${status,,}" in
    "${STATUS_BACKLOG,,}")      scope="backlog"     ;;
    "${STATUS_READY,,}")        scope="ready"       ;;
    "${STATUS_IN_PROGRESS,,}")  scope="in-progress" ;;
    "${STATUS_DONE,,}")         scope="done"        ;;
  esac
fi

if [[ "$scope" == "blockers" ]]; then
  $json && { _blockers_json; exit 0; }
  _print_blockers
  exit 0
fi

ranked_ready_json='[]'
topo_count=0

[[ "$scope" == "active" || "$scope" == "ready" ]] && _rank_ready_tickets

case "$scope" in
  backlog)
    target_file="$BACKLOG_FILE" label="$STATUS_BACKLOG" ;;
  done)
    target_file="$DONE_FILE" label="$STATUS_DONE"
    [[ -z "$status" ]] && status="$STATUS_DONE"
    scope="done" ;;
  ready)
    target_file="$QUEUE_FILE" label="$STATUS_READY"
    [[ -z "$status" ]] && status="$STATUS_READY"
    scope="active" ;;
  in-progress)
    target_file="$QUEUE_FILE" label="$STATUS_IN_PROGRESS"
    [[ -z "$status" ]] && status="$STATUS_IN_PROGRESS"
    scope="active" ;;
  *)
    target_file="$QUEUE_FILE" label="Active" ;;
esac

if $json; then
  _json_filtered "$target_file"
else
  printf '\n'
  _print_filtered "$target_file" "$label"
  printf '\n'
fi
