#!/usr/bin/env bash
# State transaction and atomic JSON update helpers for atoshell.

# ── Temporary files ──────────────────────────────────────────────────────────
_mktemp_sibling() {
  local target="$1"
  local dir base

  dir="$(_dirname "$target")"
  base="$(_basename "$target")"

  mktemp "$dir/.${base}.tmp.XXXXXX"
}

_state_tmp_cleanup() {
  local tmp="${1:-}"

  [[ -n "$tmp" ]] && rm -f "$tmp"
}

# ── Transaction paths ────────────────────────────────────────────────────────
_state_transaction_dir() {
  printf '%s/.transaction' "$ATO_DIR"
}

_state_transaction_manifest() {
  printf '%s/manifest.tsv' "$(_state_transaction_dir)"
}

_state_transaction_is_active() {
  [[ "${_STATE_TRANSACTION_ACTIVE:-false}" == true ]]
}

_state_transaction_path_allowed() {
  local path="$1"

  case "$path" in
    "$BACKLOG_FILE"|"$QUEUE_FILE"|"$DONE_FILE"|"$META_FILE")
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

_state_transaction_current_file() {
  local file="$1"
  local manifest key path after

  manifest="$(_state_transaction_manifest)"

  if _state_transaction_is_active && [[ -f "$manifest" ]]; then
    while IFS=$'\t' read -r key path; do
      if [[ "$path" == "$file" ]]; then
        after="$(_state_transaction_dir)/after/$key"
        [[ -f "$after" ]] && { printf '%s' "$after"; return 0; }
      fi
    done < "$manifest"
  fi

  printf '%s' "$file"
}

# ── Transaction staging and recovery ─────────────────────────────────────────
_state_transaction_key_for_file() {
  local file="$1"
  local manifest key path count

  _state_transaction_path_allowed "$file" || {
    printf 'Error: refusing transaction for path outside atoshell state: %s\n' "$file" >&2
    return 1
  }

  manifest="$(_state_transaction_manifest)"

  if [[ -f "$manifest" ]]; then
    while IFS=$'\t' read -r key path; do
      [[ "$path" == "$file" ]] && { printf '%s' "$key"; return 0; }
    done < "$manifest"
  fi

  count=0
  if [[ -f "$manifest" ]]; then
    while IFS= read -r _; do
      ((count += 1))
    done < "$manifest"
  fi
  key=$(( count + 1 ))

  cp "$file" "$(_state_transaction_dir)/before/$key" || return 1
  printf '%s\t%s\n' "$key" "$file" >> "$manifest" || return 1
  printf '%s' "$key"
}

_state_transaction_stage_jq() {
  local file="$1"
  local key input tmp after

  shift

  key="$(_state_transaction_key_for_file "$file")" || return 1
  input="$(_state_transaction_current_file "$file")"
  after="$(_state_transaction_dir)/after/$key"
  tmp="$(_mktemp_sibling "$after")" || return 1

  if jq "$@" "$input" > "$tmp" && jq -e . "$tmp" >/dev/null; then
    mv -f "$tmp" "$after"
  else
    rm -f "$tmp"
    return 1
  fi
}

_replace_from_copy() {
  local source="$1" path="$2" tmp
  [[ -f "$source" && ! -L "$source" && ! -L "$path" && ! -d "$path" ]] || return 1
  tmp="$(_mktemp_sibling "$path")" || return 1
  if ! cp "$source" "$tmp" || ! mv -f "$tmp" "$path"; then
    rm -f "$tmp"
    return 1
  fi
}

_state_transaction_recover() {
  local transaction_dir manifest key path
  transaction_dir="$(_state_transaction_dir)"
  manifest="$transaction_dir/manifest.tsv"
  [[ -d "$transaction_dir" ]] || return 0

  # No live files change during staging. Older journals may lack a phase file.
  if [[ ! -f "$transaction_dir/state" || $(<"$transaction_dir/state") != staging ]]; then
    [[ -f "$manifest" ]] || return 1
    while IFS=$'\t' read -r key path; do
      _state_transaction_path_allowed "$path" || continue
      [[ "$key" =~ ^[1-9][0-9]*$ ]] || return 1
      _replace_from_copy "$transaction_dir/before/$key" "$path" || return 1
    done < "$manifest" || return 1
  fi

  rm -rf "$transaction_dir" || return 1
  _STATE_TRANSACTION_ACTIVE=false
  _STATE_TRANSACTION_OWNS_LOCK=false
}

_state_transaction_begin() {
  local transaction_dir

  if [[ "${_STATE_LOCK_HELD:-false}" == true ]]; then
    _STATE_TRANSACTION_OWNS_LOCK=false
  else
    _state_write_lock || return 1
    _STATE_TRANSACTION_OWNS_LOCK=true
  fi

  _state_transaction_is_active && return 0

  transaction_dir="$(_state_transaction_dir)"
  mkdir "$transaction_dir" || return 1
  mkdir "$transaction_dir/before" "$transaction_dir/after" || return 1
  : > "$transaction_dir/manifest.tsv" || return 1
  printf 'staging\n' > "$transaction_dir/state" || return 1

  _STATE_TRANSACTION_ACTIVE=true
}

_state_transaction_commit() {
  local transaction_dir manifest
  local key path owns_lock

  _state_transaction_is_active || return 0

  transaction_dir="$(_state_transaction_dir)"
  manifest="$transaction_dir/manifest.tsv"
  printf 'committing\n' > "$transaction_dir/state" || return 1

  while IFS=$'\t' read -r key path; do
    _state_transaction_path_allowed "$path" && [[ "$key" =~ ^[1-9][0-9]*$ ]] || return 1
    [[ -f "$transaction_dir/before/$key" ]] || return 1
    _replace_from_copy "$transaction_dir/after/$key" "$path" || return 1
  done < "$manifest" || return 1

  rm -rf "$transaction_dir" || return 1
  owns_lock="${_STATE_TRANSACTION_OWNS_LOCK:-false}"
  _STATE_TRANSACTION_ACTIVE=false
  _STATE_TRANSACTION_OWNS_LOCK=false

  if [[ "$owns_lock" == true ]]; then
    _state_lock_release
  fi
}

# ── Atomic JSON updates ──────────────────────────────────────────────────────

# Atomically update a JSON file in-place using jq.
# Usage: jq_inplace <file> [jq args...]
jq_inplace() {
  local file="$1"
  local tmp owns_lock=false status=0

  shift

  if _state_transaction_is_active; then
    _state_transaction_stage_jq "$file" "$@"
    return
  fi

  if [[ "${_STATE_LOCK_HELD:-false}" != true ]]; then
    _state_lock_acquire || return 1
    owns_lock=true
  fi

  tmp="$(_mktemp_sibling "$file")"
  trap '_state_tmp_cleanup "$tmp"' RETURN

  if jq "$@" "$file" > "$tmp" && jq -e . "$tmp" >/dev/null; then
    mv -f "$tmp" "$file" || { rm -f "$tmp"; status=1; }
    trap - RETURN
  else
    rm -f "$tmp"
    trap - RETURN
    status=1
  fi

  if $owns_lock; then
    _state_lock_release
  fi

  return "$status"
}
