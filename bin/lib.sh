#!/usr/bin/env bash

SHIKUMI_REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
LAB_HOME="${LAB_HOME:-$HOME/labs}"
CHECK_FAILURES=0

say() {
  printf '%s\n' "$*"
}

ok() {
  printf '  PASS  %s\n' "$*"
}

bad() {
  printf '  FAIL  %s\n' "$*" >&2
  CHECK_FAILURES=$((CHECK_FAILURES + 1))
}

check() {
  local description="$1"
  shift
  if "$@" >/dev/null; then
    ok "$description"
  else
    bad "$description"
  fi
}

finish() {
  if (( CHECK_FAILURES == 0 )); then
    say "All checks passed."
    return 0
  fi
  printf '%s check(s) failed.\n' "$CHECK_FAILURES" >&2
  return 1
}

lab_dir() {
  local id="$1" module part padded path found=""
  if [[ ! "$id" =~ ^(0|[1-9][0-9]?)\.([1-9][0-9]*)$ ]]; then
    printf 'Invalid lab ID: %s (example: 1.1)\n' "$id" >&2
    return 2
  fi
  module="${BASH_REMATCH[1]}"
  part="${BASH_REMATCH[2]}"
  printf -v padded '%02d.%s' "$((10#$module))" "$part"
  for path in "$SHIKUMI_REPO"/labs/"$padded"-*; do
    [[ -d "$path" ]] || continue
    if [[ -n "$found" ]]; then
      printf 'More than one directory matches lab %s\n' "$id" >&2
      return 1
    fi
    found="$path"
  done
  if [[ -z "$found" ]]; then
    printf 'Lab %s has not been added yet.\n' "$id" >&2
    return 1
  fi
  printf '%s\n' "$found"
}

lab_setup() {
  local id="$1" dir dest
  dir="$(lab_dir "$id")" || return
  dest="$LAB_HOME/$id"
  mkdir -p -- "$dest"
  if [[ -d "$dir/files" ]]; then
    cp -R --update=none -- "$dir/files/." "$dest/"
  fi
  printf 'Lab %s work directory: %s\n' "$id" "$dest"
  say "Existing learner files were not overwritten."
}
