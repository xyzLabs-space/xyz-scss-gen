#!/usr/bin/env bash
# Single Responsibility: Atomic file writes, radius normalization, and input validation.

write_file() {
  local dest="$1"
  local content="$2"
  mkdir -p "$(dirname "$dest")"
  local tmp="${dest}.tmp.$$"
  printf '%s\n' "$content" > "$tmp"
  if [[ -f "$dest" ]] && cmp -s "$tmp" "$dest"; then
    rm -f "$tmp"
    return 0
  fi
  mv -f "$tmp" "$dest"
}

normalize_radius() {
  local r="$1"
  if [[ "$r" =~ ^0(\.0+)?(rem|px|em)$ ]]; then
    echo "0"
  else
    echo "$r"
  fi
}

validate_slug() {
  local label="$1"
  local value="$2"
  if [[ ! "$value" =~ ^[a-z][a-z0-9-]{1,30}$ ]]; then
    echo "❌ Invalid ${label}: '${value}' (must match ^[a-z][a-z0-9-]{1,30}$)." >&2
    exit 1
  fi
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "❌ Required command '$1' not found." >&2
    exit 1
  }
}
