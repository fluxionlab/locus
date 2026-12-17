#!/usr/bin/env bash
set -euo pipefail

is_build_path() {
  case "$1" in
    _build|_build/*|*/_build|*/_build/*)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

TARGET_ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
mkdir -p "$TARGET_ROOT/.deps"
TARGET_ROOT="$(cd "$TARGET_ROOT" && pwd)"
DELTA_LINK="$TARGET_ROOT/.deps/delta"

if [[ -n "${DELTA_DIR:-}" ]]; then
  if [[ ! -f "${DELTA_DIR}/moon.mod" ]]; then
    echo "error: DELTA_DIR='${DELTA_DIR}' does not contain moon.mod" >&2
    exit 1
  fi
  DELTA_REAL="$(cd "$DELTA_DIR" && pwd -P)"
  if [[ -d "$DELTA_LINK" && ! -L "$DELTA_LINK" ]]; then
    EXISTING_REAL="$(cd "$DELTA_LINK" && pwd -P)"
    if [[ "$EXISTING_REAL" == "$DELTA_REAL" ]]; then
      exit 0
    fi
    echo "error: '$DELTA_LINK' is an existing non-symlink directory; refusing to overwrite with DELTA_DIR='${DELTA_DIR}'" >&2
    exit 1
  fi
  ln -sfn "$DELTA_REAL" "$DELTA_LINK"
  exit 0
fi

if [[ -d "$DELTA_LINK" && -f "$DELTA_LINK/moon.mod" ]]; then
  if [[ ! -L "$DELTA_LINK" ]]; then
    # Real directory (e.g., CI actions/checkout directly into .deps/delta): keep untouched.
    exit 0
  fi
  LINK_TARGET="$(readlink "$DELTA_LINK" || true)"
  RESOLVED_TARGET="$(cd "$DELTA_LINK" 2>/dev/null && pwd -P || true)"
  if ! is_build_path "$LINK_TARGET" && [[ -n "$RESOLVED_TARGET" ]] && ! is_build_path "$RESOLVED_TARGET"; then
    exit 0
  fi
fi

CANDIDATES=(
  "$TARGET_ROOT/../delta"
  "$TARGET_ROOT/../delta/main"
  "$TARGET_ROOT/../../delta"
  "$TARGET_ROOT/../../delta/main"
)

if git -C "$TARGET_ROOT" rev-parse --git-common-dir >/dev/null 2>&1; then
  COMMON_GIT_DIR="$(cd "$TARGET_ROOT" && cd "$(git rev-parse --git-common-dir)" && pwd)"
  HUB_OR_REPO_PARENT="$(cd "$COMMON_GIT_DIR/../.." && pwd)"
  CANDIDATES+=(
    "$HUB_OR_REPO_PARENT/delta"
    "$HUB_OR_REPO_PARENT/delta/main"
  )
fi

DELTA_SRC=""
for candidate in "${CANDIDATES[@]}"; do
  if [[ -f "$candidate/moon.mod" ]]; then
    CANDIDATE_REAL="$(cd "$candidate" 2>/dev/null && pwd -P || true)"
    if [[ -z "$CANDIDATE_REAL" ]] || is_build_path "$CANDIDATE_REAL"; then
      continue
    fi
    DELTA_SRC="$CANDIDATE_REAL"
    break
  fi
done

if [[ -z "$DELTA_SRC" ]]; then
  echo "error: cannot locate fluxionlab/delta checkout (set DELTA_DIR or place delta as sibling in workspace/hub)" >&2
  exit 1
fi

if [[ -d "$DELTA_LINK" && ! -L "$DELTA_LINK" ]]; then
  echo "error: '$DELTA_LINK' is an existing non-symlink directory missing moon.mod" >&2
  exit 1
fi

ln -sfn "$DELTA_SRC" "$DELTA_LINK"
