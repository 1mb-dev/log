#!/usr/bin/env bash
# check-theme-overrides.sh -- fail when a theme rule loses to a stylesheet that
# loads after the theme. markgo links themes/<style>.css after main.css and
# components.css but before the page sheets (web/templates/base.html), so a
# theme rule with the same selector as a later sheet loses every property both
# set. Exact selectors only: a different selector of equal specificity is not
# caught. Run by `make lint` (with --optional) and `make deploy`.
#
# Usage: scripts/check-theme-overrides.sh [--optional] [--src MARKGO_DIR] [theme.css ...]
# Default source: $MARKGO_SRC, else ../markgo, else build/markgo-src, the order
# `make build` uses. --optional: with no markgo source, print SKIP and pass, so
# a fresh clone lints clean. Exit 1: a theme rule loses. Exit 2: the check
# cannot run (no source, a link it cannot read, a linked sheet missing).
set -euo pipefail
cd "$(dirname "$0")/.."

optional=0
src=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --optional) optional=1; shift ;;
        --src) src="$2"; shift 2 ;;
        *) break ;;
    esac
done
if [[ -z "$src" ]]; then
    for d in "${MARKGO_SRC:-../markgo}" build/markgo-src; do
        if [[ -d "$d" ]]; then src="$d"; break; fi
    done
fi
if [[ -z "$src" || ! -d "$src" ]]; then
    if (( optional )); then
        echo "SKIP theme overrides: no markgo source (make fetch-markgo clones it)"
        exit 0
    fi
    echo "theme overrides: no markgo source at '${src}'" >&2
    exit 2
fi
base="$src/web/templates/base.html"
if [[ ! -f "$base" ]]; then
    echo "theme overrides: $base not found; markgo's layout changed, update this check" >&2
    exit 2
fi

themes=("$@")
if (( ${#themes[@]} == 0 )); then themes=(static/css/themes/*.css); fi

if ! grep -q '/static/css/themes/' "$base"; then
    echo "theme overrides: no theme link in $base; the load order changed, update this check" >&2
    exit 2
fi

# Every <link> tag after the theme link, newlines folded so a tag split across
# lines is still one tag. A tag that names a .css file must be a plain
# /static/css/ href (any quoting, any rel, a query allowed); one this cannot
# read stops the check, since skipping it would pass a theme it never compared.
links=$(tr '\n' ' ' < "$base" | sed 's|.*/static/css/themes/[^>]*>||' | grep -o '<link[^>]*>' || true)
href_re="href=[\"']?/static/css/([A-Za-z0-9_./-]+\.css)(\?[^\"' >]*)?[\"' >]"
later=()
while IFS= read -r tag; do
    [[ "$tag" == *.css* ]] || continue
    if [[ "$tag" =~ $href_re ]] && [[ "$tag" != *themes/* ]]; then
        name="${BASH_REMATCH[1]}"
    else
        echo "theme overrides: cannot read the stylesheet link in $base: $tag" >&2
        exit 2
    fi
    if [[ -f "static/css/$name" ]]; then later+=("static/css/$name")
    elif [[ -f "$src/web/static/css/$name" ]]; then later+=("$src/web/static/css/$name")
    else
        echo "theme overrides: $base links $name, found in neither static/css nor $src/web/static/css" >&2
        exit 2
    fi
done <<< "$links"

ref=$(git -C "$src" describe --tags --always 2>/dev/null || echo "no git")
if (( ${#later[@]} == 0 )); then
    echo "ok theme overrides: the theme loads last ($src, $ref)"
    exit 0
fi

awk -F'\t' -v src="$src/" '
    FILENAME == ARGV[1] { k = $2 FS $3; if (!(k in by)) by[k] = $1; next }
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
echo "ok theme overrides (${#themes[@]} theme, ${#later[@]} later sheets, $src, $ref)"
