#!/usr/bin/env bash
# No secrets, no Russian — manual scan (run from the Agent Hooks panel button).
#
# Scans lib/, assets/, web/ and .kiro/ for:
#   - likely API keys / tokens / secrets;
#   - Cyrillic text.
# The language-picker native names in lib/data/languages.dart and any
# runtime translation strings are allowed, so languages.dart is skipped for
# the Cyrillic check.
#
# Reports findings; it never edits files. Exit code is always 0: report only.

set -u

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$repo_root" || exit 0

roots=(lib assets web .kiro)

# Cyrillic is matched with perl: BSD grep on macOS has no -P.
# Build a file list, skipping binaries and known-safe files.
list_files() {
  for r in "${roots[@]}"; do
    [ -d "$r" ] || continue
    find "$r" -type f \
      ! -iname '*.webp' ! -iname '*.png' ! -iname '*.jpg' ! -iname '*.jpeg' \
      ! -iname '*.gif' ! -iname '*.bmp' ! -iname '*.ico' \
      ! -iname '*.mp3' ! -iname '*.ogg' ! -iname '*.wav' ! -iname '*.m4a' \
      ! -iname '*.ttf' ! -iname '*.otf' ! -iname '*.woff' ! -iname '*.woff2' \
      2>/dev/null
  done
}

secret_hits=()
cyrillic_hits=()

# -- secrets ----------------------------------------------------------------
# Patterns for common key shapes and secret-looking assignments.
secret_patterns=(
  'AKIA[0-9A-Z]{16}'                                  # AWS access key id
  'AIza[0-9A-Za-z_-]{35}'                             # Google API key
  'ghp_[0-9A-Za-z]{36}'                               # GitHub token
  'sk-[0-9A-Za-z]{20,}'                               # OpenAI-style secret key
  'xox[baprs]-[0-9A-Za-z-]{10,}'                      # Slack token
  '-----BEGIN [A-Z ]*PRIVATE KEY-----'               # private key block
  '(api[_-]?key|secret|token|passwd|password|bearer)[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"']{8,}'
)

while IFS= read -r f; do
  [ -n "$f" ] || continue
  for pat in "${secret_patterns[@]}"; do
    while IFS= read -r line; do
      [ -n "$line" ] && secret_hits+=("$f:$line")
    done < <(grep -nEi "$pat" "$f" 2>/dev/null)
  done
done < <(list_files)

# -- Cyrillic ---------------------------------------------------------------
while IFS= read -r f; do
  [ -n "$f" ] || continue
  # Allowed: the language picker native names.
  case "$f" in
    */lib/data/languages.dart|lib/data/languages.dart) continue ;;
  esac
  while IFS= read -r line; do
    [ -n "$line" ] && cyrillic_hits+=("$f:$line")
  done < <(perl -CSD -ne 'print "$.:$_" if /[\x{0400}-\x{04FF}]/' "$f" 2>/dev/null)
done < <(list_files)

# -- report -----------------------------------------------------------------
echo "No secrets, no Russian — scan of lib/, assets/, web/, .kiro/"

if [ "${#secret_hits[@]}" -gt 0 ]; then
  echo "Possible secrets / API keys / tokens:"
  for h in "${secret_hits[@]}"; do
    echo "  - $h"
  done
else
  echo "  No API keys / tokens / secrets found."
fi

if [ "${#cyrillic_hits[@]}" -gt 0 ]; then
  echo "Cyrillic text found (language-picker native names are excluded):"
  for h in "${cyrillic_hits[@]}"; do
    echo "  - $h"
  done
else
  echo "  No Cyrillic text found."
fi

exit 0
