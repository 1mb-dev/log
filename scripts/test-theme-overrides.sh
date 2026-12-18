#!/usr/bin/env bash
# test-theme-overrides.sh -- cases for scripts/css-rules.awk and
# scripts/check-theme-overrides.sh, run by `make lint`. Parser cases give the
# expected "selector property" pairs, sorted and joined by "|".
set -euo pipefail
cd "$(dirname "$0")/.."

fails=0
rules() {
    local want="$1" name="$2" css="$3" got
    got=$(printf '%s' "$css" | awk -f scripts/css-rules.awk | cut -f2,3 | tr '\t' ' ' | sort | paste -sd'|' -)
    if [[ "$got" != "$want" ]]; then
        echo "FAIL $name: want '${want}', got '${got}'"
        fails=$((fails + 1))
    fi
}

rules '.a color|.a margin|.b color|.b margin' "selector list"   '.a, .b { color: red; margin: 0 }'
rules '.a color'                     "inside @media"            '@media (min-width: 1px) { .a { color: red } }'
rules ''                             "@keyframes skipped"       '@keyframes k { from { opacity: 0 } to { opacity: 1 } }'
rules ''                             "@font-face skipped"       '@font-face { font-family: X; src: url(x.woff2) }'
rules '.a color'                     "comment ignored"          '/* .x { color: red } */ .a { color: red }'
rules '.a color'                     "@import skipped"          '@import url(x.css); .a { color: red }'
rules ':not(.a, .b) color'           "comma inside parens"      ':not(.a, .b) { color: red }'
rules '.a > .b color'                "child combinator spacing" '.a>.b { color: red }'
rules '.a .b color'                  "whitespace collapsed"     '.a
    .b { color: red }'
rules ':root --w'                    "custom property"          ':root { --w: 48rem }'
rules '.a background'                "data url"                 ".a { background: url(\"data:image/svg+xml;charset=utf8,<svg xmlns='http://x'>\") }"

# Fixture cases: tracked markgo-shaped sources under scripts/testdata, one per
# template form the check must refuse or read. The exit code must match
# exactly: 0 clean, 1 a theme rule loses, 2 the check cannot run.
fx() {
    local want="$1" name="$2" got=0
    shift 2
    scripts/check-theme-overrides.sh "$@" >/dev/null 2>&1 || got=$?
    if [[ "$got" != "$want" ]]; then
        echo "FAIL $name: want exit ${want}, got ${got}"
        fails=$((fails + 1))
    fi
}

T=scripts/testdata/theme-overrides
fx 1 "losing rule"                    --src "$T/normal" "$T/losing.css"
fx 0 "raised, unset, earlier sheet"   --src "$T/normal" "$T/clean.css"
fx 0 "theme loads last"               --src "$T/theme-last" "$T/losing.css"
fx 1 "invalid byte after the sheets"  --src "$T/invalid-byte" "$T/losing.css"
fx 2 "query string on a link"         --src "$T/query-string" "$T/losing.css"
fx 2 "linked sheet missing"           --src "$T/missing-sheet" "$T/losing.css"
fx 2 "asset helper href"              --src "$T/asset-helper" "$T/losing.css"
fx 2 "two links on one line"          --src "$T/two-per-line" "$T/losing.css"
fx 2 "rel single-quoted"              --src "$T/rel-single-quoted" "$T/losing.css"
fx 2 "theme path mentioned later"     --src "$T/later-theme-mention" "$T/losing.css"
fx 2 "templated href"                 --src "$T/templated-href" "$T/losing.css"
fx 2 "tag split across lines"         --src "$T/split-tag" "$T/losing.css"
fx 2 "no </head>"                     --src "$T/no-head-end" "$T/losing.css"
fx 2 "two theme links"                --src "$T/two-theme-links" "$T/losing.css"
fx 2 "no templates, strict"           --src "$T/no-templates" "$T/losing.css"
fx 0 "no templates, optional"         --optional --src "$T/no-templates" "$T/losing.css"
fx 2 "no source, strict"              --src "$T/absent" "$T/losing.css"
fx 0 "no source, optional"            --optional --src "$T/absent" "$T/losing.css"
fx 2 "theme file missing"             --src "$T/normal" "$T/absent.css"
fx 2 "<style> in a page head block"   --src "$T/head-block-style" "$T/clean.css"
fx 2 "link in a page head block"      --src "$T/head-block-link" "$T/clean.css"
fx 2 "<style> after </head>"          --src "$T/body-style" "$T/clean.css"
fx 1 "other template, no CSS"         --src "$T/other-template" "$T/losing.css"
got=0
THEMES_DIR="$T/no-templates" scripts/check-theme-overrides.sh --src "$T/normal" >/dev/null 2>&1 || got=$?
if [[ "$got" != 0 ]]; then echo "FAIL no theme overlay: want exit 0, got $got"; fails=$((fails + 1)); fi

# Real markgo cases, when a markgo source with base.html is present: the source
# is picked as make passes it (MARKGO_SRC), else ../markgo, else build/markgo-src.
check() {
    local want="$1" name="$2" css="$3" got=0
    scripts/check-theme-overrides.sh --src "$src" <(printf '%s' "$css") >/dev/null 2>&1 || got=$?
    if [[ "$got" != "$want" ]]; then
        echo "FAIL $name: want exit ${want}, got ${got}"
        fails=$((fails + 1))
    fi
}

src=""
if [[ -n "${MARKGO_SRC:-}" ]]; then candidates=("$MARKGO_SRC"); else candidates=(../markgo build/markgo-src); fi
for d in "${candidates[@]}"; do
    if [[ -f "$d/web/templates/base.html" ]]; then src="$d"; break; fi
done
if [[ -n "$src" ]]; then
    check 1 "markgo: same selector as a later sheet"  '.feed-filters { flex-wrap: nowrap }'
    check 0 "markgo: raised selector"                 'body .feed-filters { flex-wrap: nowrap }'
    check 0 "markgo: property the later sheet leaves" '.feed-filters { overflow-x: auto }'
    check 0 "markgo: sheet before the theme"          '.container { padding: 0 }'
else
    echo "SKIP real markgo cases: no markgo source with web/templates/base.html"
fi

if (( fails > 0 )); then
    echo "theme overrides: $fails case(s) failed"
    exit 1
fi
echo "theme overrides: all cases pass"
