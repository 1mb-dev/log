#!/usr/bin/env bash
# test-import-gate.sh -- cases for scripts/tag-gate.awk, run by `make lint`.
# Each case is the expected line number (empty: passes) and the markdown.
# shellcheck disable=SC2016  # backticks in the cases are markdown fences, not substitutions
set -euo pipefail
cd "$(dirname "$0")/.."

fails=0
check() {
    local want="$1" name="$2" body="$3" got
    got=$(printf '%b' "$body" | awk -f scripts/tag-gate.awk)
    if [[ "$got" != "$want" ]]; then
        echo "FAIL $name: want '${want}', got '${got}'"
        fails=$((fails + 1))
    fi
}

check 2 "stray tool markup"      'text\n</content>\n</invoke>\n'
check 3 "bare tag"               'a\n\n<details>\n'
check 3 "self-closing, indented" 'a\n\n  <br/>\n'
check 3 "heading tag"            'a\n\n<h2>\nTitle\n</h2>\n'
check 3 "tab before attribute"   'a\n\n<div\tclass="x">\n'
check 3 "namespaced tag"         'a\n\n<x:y>\n'
check 3 "indented in a list"     '- item\n\n    <div>\n'
check 2 "continuation line"      'text\n    <div>\n'
check 2 "tab continuation"       'text\n\t<div>\n'
check 3 "indented code"          'a\n\n    <div>\n'
check 7 "after a closed fence"   'a\n\n```\n<p>\n```\n\n<p>\n'
check "" "fenced"                'a\n\n```html\n<details>\n</details>\n```\n'
check "" "nested fence"          'a\n\n````md\n```\n<p>\n```\n````\n'
check "" "tilde inside backtick" 'a\n\n```\n~~~\n<p>\n~~~\n```\n'
check "" "fence with info text"  'a\n\n```js\nx\n``` not a close\n<p>\n```\n'
check "" "fence in a list"       '- item\n\n    ```html\n    <div>\n    ```\n'
check "" "tel autolink"          'a\n<tel:5551234>\n'
check "" "urn autolink"          'a\n<urn:isbn:0451450523>\n'
check "" "https autolink"        'a\n<https://example.com>\n'
check "" "mailto autolink"       'a\n<mailto:a@b.com>\n'
check "" "inline tag in prose"   'a line with <kbd>Ctrl</kbd> in it\n'

if (( fails > 0 )); then
    echo "tag gate: $fails case(s) failed"
    exit 1
fi
echo "tag gate: all cases pass"
