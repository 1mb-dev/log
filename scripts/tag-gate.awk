# tag-gate.awk -- print the line number of the first line that is only an HTML
# tag, outside a code fence, and exit. Used by import-inbox.sh; cases live in
# test-import-gate.sh.
#
# A fence closes only on its own character at its opening length or longer.
# Indented code is not exempt: an indented tag in a list item is still HTML.
# A name part after ':' must start with a letter, so autolinks such as
# <tel:5551234> pass.

match($0, /^[[:space:]]*(```+|~~~+)/) {
    f = substr($0, RSTART, RLENGTH); sub(/^[[:space:]]+/, "", f)
    if (!fc) { fc = substr(f, 1, 1); fn = length(f); next }
    if (substr(f, 1, 1) == fc && length(f) >= fn && substr($0, RSTART + RLENGTH) ~ /^[[:space:]]*$/) { fc = ""; next }
}
!fc && /^[[:space:]]*<\/?[A-Za-z][A-Za-z0-9_-]*(:[A-Za-z][A-Za-z0-9_-]*)?([[:space:]][^>]*)?\/?>[[:space:]]*$/ { print NR; exit }
