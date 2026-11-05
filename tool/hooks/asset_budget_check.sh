#!/usr/bin/env bash
# Asset budget check — runs when an image under assets/images/ is added or
# changed.
#
# Enforces the limits from tech.md:
#   backgrounds  <= 400 KB   (names with backdrop/background/bg)
#   sprites/frames <= 150 KB (everything else under assets/images/)
# and the allowed formats WebP / PNG / JPEG.
#
# Reports files that are over budget or in a disallowed format; it never
# changes the files. Exit code is always 0: this hook reports, it does not
# block.

set -u

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$repo_root" || exit 0

BG_LIMIT=$((400 * 1024))     # 400 KB
SPRITE_LIMIT=$((150 * 1024)) # 150 KB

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
    *assets/images/*) files=("$changed_path") ;;
    *) exit 0 ;;  # not an image asset, nothing to do
  esac
else
  while IFS= read -r f; do
    [ -n "$f" ] && files+=("$f")
  done < <(find assets/images -type f \
    \( -iname '*.webp' -o -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \
       -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.tif' -o -iname '*.tiff' \) 2>/dev/null)
fi

[ "${#files[@]}" -eq 0 ] && exit 0

# Portable file size in bytes (macOS stat -f, GNU stat -c).
filesize() {
  stat -f%z "$1" 2>/dev/null || stat -c%s "$1" 2>/dev/null || echo 0
}

human() {
  python3 -c 'import sys; print(f"{int(sys.argv[1])/1024:.0f} KB")' "$1"
}

problems=()

for f in "${files[@]}"; do
  rel="${f#"$repo_root"/}"
  [ -f "$f" ] || continue

  name="$(basename "$f")"
  lname="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')"

  # format check
  case "$lname" in
    *.webp|*.png|*.jpg|*.jpeg) : ;;  # allowed
    *) problems+=("$rel: disallowed format (use WebP, PNG or JPEG)") ;;
  esac

  # budget check: backgrounds vs sprites/frames. Backdrops/covers are the
  # large full-screen scene images (tech.md: <= 400 KB); everything else is a
  # sprite or animation frame (<= 150 KB).
  case "$lname" in
    *backdrop*|*background*|*_bg*|*bg_*|*cover*|*scene*)
      limit=$BG_LIMIT; kind="background (<= 400 KB)" ;;
    *)
      limit=$SPRITE_LIMIT; kind="sprite/frame (<= 150 KB)" ;;
  esac

  size="$(filesize "$f")"
  if [ "$size" -gt "$limit" ]; then
    problems+=("$rel: $(human "$size") exceeds $kind")
  fi
done

if [ "${#problems[@]}" -gt 0 ]; then
  echo "Asset budget check found images over budget or in a wrong format:"
  for p in "${problems[@]}"; do
    echo "  - $p"
  done
  echo "Compress the files (the author supplies the art); this hook does not change them."
else
  echo "Asset budget check: all checked images are within budget and in an allowed format."
fi

exit 0
