#!/usr/bin/env bash
# check-theme-overrides.sh -- fail when a theme rule loses to a stylesheet that
# loads after the theme. markgo links themes/<style>.css after main.css and
# components.css but before the page sheets (web/templates/base.html), so a
# theme rule with the same selector as a later sheet loses every property both
# set. Exact selectors only: a different selector of equal specificity is not
# caught. Run by `make lint`.
#
# Usage: scripts/check-theme-overrides.sh [--src MARKGO_DIR] [theme.css ...]
# Default source: build/markgo-src (the pinned tag), else ../markgo. With no
# markgo source, the check prints SKIP and passes: a fresh clone lints clean.
set -euo pipefail
cd "$(dirname "$0")/.."

src=""
if [[ "${1:-}" == "--src" ]]; then
    src="$2"
    shift 2
else
    for d in build/markgo-src ../markgo; do
        if [[ -f "$d/web/templates/base.html" ]]; then src="$d"; break; fi
    done
fi
if [[ -z "$src" ]]; then
    echo "SKIP theme overrides: no markgo source (make fetch-markgo clones it)"
    exit 0
fi
base="$src/web/templates/base.html"
[[ -f "$base" ]] || { echo "theme overrides: $base not found" >&2; exit 2; }

themes=("$@")
if (( ${#themes[@]} == 0 )); then themes=(static/css/themes/*.css); fi

if ! grep -q 'href="/static/css/themes/' "$base"; then
    echo "theme overrides: no theme link in $base; the load order changed, update this check" >&2
    exit 2
fi

# Sheets linked after the theme. A file under static/css overlays markgo's.
later=()
while IFS= read -r name; do
    if [[ -f "static/css/$name" ]]; then later+=("static/css/$name")
    else later+=("$src/web/static/css/$name"); fi
done < <(awk '/href="\/static\/css\/themes\//{seen=1; next} seen' "$base" \
    | grep -o 'href="/static/css/[^"]*\.css"' | sed 's|^href="/static/css/||; s|"$||')

if (( ${#later[@]} == 0 )); then
    echo "ok theme overrides: the theme loads last"
    exit 0
fi

awk -F'\t' -v src="$src/" '
    FNR == NR { k = $2 FS $3; if (!(k in by)) by[k] = $1; next }
    {
        k = $2 FS $3
        if ((k in by) && !(k in said)) {
            said[k] = 1
            w = by[k]; sub("^" src, "markgo:", w)
            printf "LOSES %s: %s { %s } to %s\n", $1, $2, $3, w
            bad = 1
        }
    }
    END { exit bad }
' <(awk -f scripts/css-rules.awk "${later[@]}") <(awk -f scripts/css-rules.awk "${themes[@]}") || {
    echo "theme overrides: raise the selector (body .x) or drop the rule" >&2
    exit 1
}
echo "ok theme overrides (${#themes[@]} theme, ${#later[@]} later sheets, $src)"
