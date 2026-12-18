#!/usr/bin/env bash
# check-theme-overrides.sh -- fail when a theme rule loses to a stylesheet that
# loads after the theme. markgo links themes/<style>.css after main.css and
# components.css but before the page sheets (web/templates/base.html), so a
# theme rule with the same selector as a later sheet loses every property both
# set. Run by `make lint` (with --optional) and `make deploy`.
#
# The check reads base.html fail-closed: one theme link, then up to </head>
# every line that mentions css, a stylesheet, <link or <style must be exactly
#   <link rel="stylesheet" href="/static/css/NAME.css">
# After </head>, and in every other template (the per-page head blocks among
# them), nothing may load CSS. Any other form exits 2 rather than being
# guessed at. Known limits: exact
# selector matches only (a different selector of equal specificity is not
# caught), and shorthand against longhand (theme margin-top, later margin) is
# not caught.
#
# Usage: scripts/check-theme-overrides.sh [--optional] [--src MARKGO_DIR] [theme.css ...]
# Default source: $MARKGO_SRC, else ../markgo, else build/markgo-src, the order
# `make build` uses. --optional: with no source dir or no base.html in it,
# print SKIP and pass (a fresh clone lints clean; deploy runs without it).
# Default themes: every .css in $THEMES_DIR (static/css/themes); none there
# means nothing to check, so a fork without a theme overlay passes.
# Exit 0 clean, 1 a theme rule loses, 2 the check cannot run.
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
base="$src/web/templates/base.html"
if [[ -z "$src" || ! -f "$base" ]]; then
    if (( optional )); then
        echo "SKIP theme overrides: no ${src:-markgo source}/web/templates/base.html (make deploy stops on this)"
        exit 0
    fi
    echo "theme overrides: ${src:-no markgo source}: web/templates/base.html not found" >&2
    exit 2
fi

themes=("$@")
if (( ${#themes[@]} == 0 )); then
    shopt -s nullglob
    themes=("${THEMES_DIR:-static/css/themes}"/*.css)
    shopt -u nullglob
    if (( ${#themes[@]} == 0 )); then
        echo "ok theme overrides: no theme in ${THEMES_DIR:-static/css/themes}, nothing to check"
        exit 0
    fi
fi
for t in "${themes[@]}"; do
    [[ -r "$t" ]] || { echo "theme overrides: theme file $t not readable" >&2; exit 2; }
done

# One awk pass over base.html: prints SHEET <name> for each later sheet, or a
# reason and exits non-zero.
if ! sheets=$(LC_ALL=C awk '
    /\/static\/css\/themes\// { themes++; if (themes == 1) { seen = 1; next } }
    !seen { next }
    /<\/head>/ { closed = 1; next }
    closed && tolower($0) ~ /<style|stylesheet|\.css|as="style"/ {
        printf "line %d loads CSS after </head>\n", NR
        bad = 1
        exit
    }
    closed { next }
    tolower($0) ~ /css|stylesheet|<link|<style/ {
        line = $0
        sub(/^[ \t]+/, "", line); sub(/[ \t\r]+$/, "", line)
        if (line ~ /^<link rel="stylesheet" href="\/static\/css\/[A-Za-z0-9_-]+\.css">$/) {
            name = line
            sub(/^<link rel="stylesheet" href="\/static\/css\//, "", name)
            sub(/">$/, "", name)
            print "SHEET " name
        } else {
            printf "line %d is not a plain stylesheet link: %s\n", NR, line
            bad = 1
            exit
        }
    }
    END {
        if (bad) exit 3
        if (themes != 1) { printf "%d theme links (want 1)\n", themes; exit 3 }
        if (!closed) { print "no </head> after the theme link"; exit 3 }
    }
' "$base"); then
    echo "theme overrides: $base: ${sheets##*$'\n'}; markgo's head changed, update this check" >&2
    exit 2
fi

# The other templates, the per-page head blocks base.html pulls in after the
# theme among them, must load no CSS of their own.
others=()
while IFS= read -r f; do
    [[ "$f" == "$base" ]] || others+=("$f")
done < <(find "$src/web/templates" -type f -name '*.html' | sort)
if (( ${#others[@]} > 0 )) && ! hit=$(LC_ALL=C awk '
    tolower($0) ~ /<style|stylesheet|\.css|as="style"/ { printf "%s:%d", FILENAME, FNR; found = 1; exit }
    END { if (found) exit 3 }
' "${others[@]}"); then
    echo "theme overrides: $hit loads CSS outside base.html's head; markgo's templates changed, update this check" >&2
    exit 2
fi

later=()
while IFS= read -r entry; do
    [[ -z "$entry" ]] && continue
    name="${entry#SHEET }"
    if [[ -f "static/css/$name" ]]; then later+=("static/css/$name")
    elif [[ -f "$src/web/static/css/$name" ]]; then later+=("$src/web/static/css/$name")
    else
        echo "theme overrides: $base links $name, found in neither static/css nor $src/web/static/css" >&2
        exit 2
    fi
done <<< "$sheets"

ref=$(git -C "$src" describe --tags --always 2>/dev/null || echo "no git")
if (( ${#later[@]} == 0 )); then
    echo "ok theme overrides: the theme loads last ($src, $ref)"
    exit 0
fi

later_rules=$(awk -f scripts/css-rules.awk "${later[@]}") || { echo "theme overrides: could not read the later sheets" >&2; exit 2; }
theme_rules=$(awk -f scripts/css-rules.awk "${themes[@]}") || { echo "theme overrides: could not read the theme" >&2; exit 2; }
if [[ -z "$later_rules" ]]; then
    echo "theme overrides: the later sheets yielded no rules" >&2
    exit 2
fi

if ! awk -F'\t' -v src="$src/" '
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
' <(printf '%s\n' "$later_rules") <(printf '%s\n' "$theme_rules"); then
    echo "theme overrides: raise the selector (body .x) or drop the rule" >&2
    exit 1
fi
echo "ok theme overrides (${#themes[@]} theme, ${#later[@]} later sheets, $src, $ref)"
