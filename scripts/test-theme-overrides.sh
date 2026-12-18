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

# Driver cases: the source is picked the way check-theme-overrides.sh picks
# it, passed explicitly, and the exit code must match exactly (2, "cannot
# run", never counts as a loss).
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
    if [[ -d "$d" ]]; then src="$d"; break; fi
done
if [[ -n "$src" ]]; then
    check 1 "same selector as a later sheet"  '.feed-filters { flex-wrap: nowrap }'
    check 0 "raised selector"                 'body .feed-filters { flex-wrap: nowrap }'
    check 0 "property the later sheet leaves" '.feed-filters { overflow-x: auto }'
    check 0 "sheet before the theme"          '.container { padding: 0 }'
else
    echo "SKIP theme override cases: no markgo source"
fi

if (( fails > 0 )); then
    echo "theme overrides: $fails case(s) failed"
    exit 1
fi
echo "theme overrides: all cases pass"
