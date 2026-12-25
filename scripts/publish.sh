#!/bin/bash
# Publish an allow-listed copy of TOA Max to the public repository.
#
# The Mac project folder is the source of truth. This script builds a clean
# public tree from an explicit allow-list, replaces the content of a fresh
# clone of the public repository, runs a safety scan, then commits and pushes
# to main.
#
# Usage:
#   scripts/publish.sh            # scan, commit and push to main
#   scripts/publish.sh --dry-run  # clone, stage and print the plan; no commit or push
set -euo pipefail

usage() { echo "usage: $0 [--dry-run]" >&2; }

DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $arg" >&2; usage; exit 2 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PUBLIC_URL="${PUBLIC_REPO_URL:-https://github.com/toa-sa/toa-max-macos.git}"

# Exact allow-list — nothing outside these paths is published.
ALLOW=(
  .editorconfig
  .gitignore
  LICENSE
  NOTICE
  README.md
  README.ar.md
  CHANGELOG.md
  build.sh
  Sources
  Resources
  Tests
  .github
  scripts
  docs/preview.png
  docs/features.md
  docs/features.ar.md
  docs/install.md
  docs/install.ar.md
  docs/architecture.md
  docs/architecture.ar.md
)
OPTIONAL_ALLOW=(docs/screenshots)

# Local-only paths that must never be copied to the public tree.
SLASH="/"
LOCAL_ONLY=("docs${SLASH}reviews" "docs${SLASH}superpowers" "docs${SLASH}design" "build" ".worktrees" ".superpowers" "dist" "derived")

STAGE="$(mktemp -d "${TMPDIR:-/tmp}/toamax-publish-stage.XXXXXX")"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/toamax-publish-work.XXXXXX")"
cleanup() { rm -rf "$STAGE" "$WORK"; }
trap cleanup EXIT

# 1. Build the public tree from the allow-list.
for path in "${ALLOW[@]}"; do
  if [ ! -e "$ROOT/$path" ]; then
    echo "✗ allow-listed path is missing from the project: $path" >&2
    exit 1
  fi
  mkdir -p "$STAGE/$(dirname "$path")"
  cp -R "$ROOT/$path" "$STAGE/$path"
done
for path in "${OPTIONAL_ALLOW[@]}"; do
  if [ -e "$ROOT/$path" ]; then
    mkdir -p "$STAGE/$(dirname "$path")"
    cp -R "$ROOT/$path" "$STAGE/$path"
  fi
done
while IFS= read -r -d '' junk; do
  rm -f "$junk"
done < <(find "$STAGE" -type f -name '.DS_Store' -print0)

for forbidden in "${LOCAL_ONLY[@]}"; do
  if [ -e "$STAGE/$forbidden" ]; then
    echo "✗ forbidden path reached the staging tree: $forbidden" >&2
    exit 1
  fi
done

# 2. Clone the public repository and replace its content with the allow-list.
echo "→ Cloning $PUBLIC_URL"
git clone --quiet "$PUBLIC_URL" "$WORK/public"
CLONE="$WORK/public"
git -C "$CLONE" checkout --quiet main

# Remove every tracked file from the clone (keeping .git), then copy the
# allow-listed tree in. The public tree ends up exactly the allow-list.
git -C "$CLONE" rm -r --quiet --ignore-unmatch .
cp -R "$STAGE/." "$CLONE/"
git -C "$CLONE" add -A

if git -C "$CLONE" diff --cached --name-only | grep -Eq '^\.(superpowers|worktrees)/'; then
  echo "✗ local-only directory staged (.superpowers or .worktrees)" >&2
  exit 1
fi

# 3. Safety scan: no local paths, no token patterns, no internal docs.
#    The pattern is assembled from pieces so this script never matches itself.
UNDER="_"
SCAN="${SLASH}Users${SLASH}|${SLASH}private${SLASH}var|ghp${UNDER}|github_pat${UNDER}|sk-[A-Za-z0-9_-]{20,}|docs${SLASH}reviews|docs${SLASH}superpowers"
SCAN_STATUS=0
SCAN_HITS="$(git -C "$CLONE" grep --cached -nE "$SCAN" -- . 2>&1)" || SCAN_STATUS=$?
if [ "$SCAN_STATUS" -gt 1 ]; then
  echo "✗ safety scan could not run:" >&2
  printf '%s\n' "$SCAN_HITS" >&2
  exit 1
fi
if [ -n "$SCAN_HITS" ]; then
  printf '%s\n' "$SCAN_HITS" >&2
  echo "✗ safety scan failed: the lines above must not be published" >&2
  exit 1
fi
echo "✓ Safety scan passed (no local paths, tokens or internal docs)."

# Best-effort second opinion from gitleaks when it is installed.
if command -v gitleaks >/dev/null 2>&1; then
  if gitleaks dir "$STAGE" --no-banner --redact --exit-code 1 --log-level error; then
    echo "✓ gitleaks found no secrets."
  else
    echo "✗ gitleaks found potential secrets in the public tree (see above)." >&2
    exit 1
  fi
else
  echo "→ gitleaks not installed — skipped (regex scan only)."
fi

# 4. Report what is copied and what is removed from the public tree.
echo "→ Allow-listed paths in the public tree:"
for path in "${ALLOW[@]}"; do
  echo "   + $path"
done
for path in "${OPTIONAL_ALLOW[@]}"; do
  if [ -e "$STAGE/$path" ]; then echo "   + $path"; fi
done
echo "→ Local-only paths excluded (never copied):"
for path in "${LOCAL_ONLY[@]}"; do
  if [ -e "$ROOT/$path" ]; then echo "   ! $path"; fi
done
echo "→ Files removed from the public tree:"
DELETED_LIST="$(git -C "$CLONE" diff --cached --name-only --diff-filter=D || true)"
if [ -n "$DELETED_LIST" ]; then
  printf '%s\n' "$DELETED_LIST" | sed 's/^/   - /'
else
  echo "   (none)"
fi
STAGED_COUNT="$(git -C "$CLONE" diff --cached --name-only | wc -l | tr -d ' ')"
TREE_COUNT="$(git -C "$CLONE" ls-files | wc -l | tr -d ' ')"
echo "→ Public tree files ($TREE_COUNT):"
git -C "$CLONE" ls-files | sed 's/^/   /'
echo "→ Files changed vs. main: $STAGED_COUNT"

if [ "$DRY_RUN" -eq 1 ]; then
  echo "[dry-run] Not committing or pushing."
  exit 0
fi

# 5. Commit and push to main.
if git -C "$CLONE" diff --cached --quiet; then
  echo "✓ Public repository already up to date — nothing to commit."
  exit 0
fi
VERSION="$(grep -o '<key>CFBundleShortVersionString</key><string>[^<]*' "$ROOT/build.sh" | sed 's/.*<string>//' | head -n 1 || true)"
git -C "$CLONE" commit --quiet -m "chore: publish TOA Max ${VERSION:-public tree}"
git -C "$CLONE" push origin main
echo "✓ Published to $PUBLIC_URL (main)"
