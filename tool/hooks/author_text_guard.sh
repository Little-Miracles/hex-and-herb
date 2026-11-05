#!/usr/bin/env bash
# Author text guard — runs when a file in assets/data/ (*.json) is saved.
#
# Checks three things and reports problems to stdout; it never edits texts.
#   1. the JSON is valid;
#   2. it contains no Cyrillic characters;
#   3. no player-facing text changed versus the last git commit.
#
# The changed file path is read from the hook JSON on stdin (field
# "filePath" / "path"); if absent, every assets/data/*.json file is checked.
# Exit code is always 0: this hook reports, it does not block.

set -u

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$repo_root" || exit 0

# -- figure out which files to check ----------------------------------------
stdin_json=""
if [ ! -t 0 ]; then
  stdin_json="$(cat 2>/dev/null || true)"
fi

changed_path=""
if [ -n "$stdin_json" ]; then
  changed_path="$(
    printf '%s' "$stdin_json" | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
for k in ("filePath", "path", "file"):
    v = d.get(k)
    if isinstance(v, str) and v:
        print(v)
        break
' 2>/dev/null
  )"
fi

files=()
if [ -n "$changed_path" ]; then
  case "$changed_path" in
    *assets/data/*.json) files=("$changed_path") ;;
    *) exit 0 ;;  # not a data JSON file, nothing to do
  esac
else
  while IFS= read -r f; do
    [ -n "$f" ] && files+=("$f")
  done < <(find assets/data -name '*.json' -type f 2>/dev/null)
fi

[ "${#files[@]}" -eq 0 ] && exit 0

problems=()

for f in "${files[@]}"; do
  rel="${f#"$repo_root"/}"
  [ -f "$f" ] || continue

  # 1. valid JSON
  if ! python3 -c 'import json,sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$f" 2>/dev/null; then
    problems+=("$rel: invalid JSON")
    continue
  fi

  # 2. no Cyrillic characters
  if grep -nP '[\x{0400}-\x{04FF}]' "$f" >/dev/null 2>&1; then
    lines="$(grep -nP '[\x{0400}-\x{04FF}]' "$f" | cut -d: -f1 | tr '\n' ',' | sed 's/,$//')"
    problems+=("$rel: Cyrillic characters found on line(s) $lines")
  fi

  # 3. player-facing string values changed vs last commit
  if git cat-file -e "HEAD:$rel" 2>/dev/null; then
    diff_report="$(
      python3 - "$rel" <<'PY'
import json, subprocess, sys

rel = sys.argv[1]

def strings(obj, path="$"):
    out = {}
    if isinstance(obj, dict):
        for k, v in obj.items():
            out.update(strings(v, f"{path}.{k}"))
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            out.update(strings(v, f"{path}[{i}]"))
    elif isinstance(obj, str):
        out[path] = obj
    return out

try:
    old_raw = subprocess.check_output(
        ["git", "show", f"HEAD:{rel}"], stderr=subprocess.DEVNULL
    ).decode("utf-8")
    old = strings(json.loads(old_raw))
    new = strings(json.load(open(rel, encoding="utf-8")))
except Exception:
    sys.exit(0)

for k in sorted(set(old) | set(new)):
    if old.get(k) != new.get(k):
        print(k)
PY
    )"
    if [ -n "$diff_report" ]; then
      count="$(printf '%s\n' "$diff_report" | grep -c .)"
      paths="$(printf '%s' "$diff_report" | tr '\n' ' ')"
      problems+=("$rel: $count player-facing text value(s) changed vs last commit (paths: $paths)")
    fi
  fi
done

if [ "${#problems[@]}" -gt 0 ]; then
  echo "Author text guard found issues in assets/data:"
  for p in "${problems[@]}"; do
    echo "  - $p"
  done
  echo "Texts are the author's — do not fix them here; confirm the changes were requested."
else
  echo "Author text guard: assets/data JSON is valid, no Cyrillic, no player-facing text changes vs last commit."
fi

exit 0
