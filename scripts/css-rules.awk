# css-rules.awk -- print one line per selector and property a stylesheet sets:
#   <file>\t<selector>\t<property>
# Rules inside @media, @supports, @container and @layer count; @font-face,
# @keyframes and other at-rule blocks are skipped. Selectors are split on
# top-level commas and their whitespace collapsed. Not a full CSS parser: a
# brace or semicolon inside a string or url() ends the token it is in.

BEGIN { RS = "\001" }  # one record per file

{
    css = $0
    out = ""
    while ((i = index(css, "/*")) > 0) {
        out = out substr(css, 1, i - 1)
        css = substr(css, i + 2)
        j = index(css, "*/")
        if (j == 0) { css = ""; break }
        css = substr(css, j + 2)
    }
    parse(FILENAME, out css)
}

function parse(file, css,    n, k, c, buf, depth, pre, kind, sel) {
    depth = 0
    buf = ""
    n = length(css)
    for (k = 1; k <= n; k++) {
        c = substr(css, k, 1)
        if (c == "{") {
            pre = trim(buf)
            buf = ""
            depth++
            if (depth > 1 && kind[depth - 1] != "group") kind[depth] = "skip"
            else if (pre ~ /^@(media|supports|container|layer)/) kind[depth] = "group"
            else if (pre ~ /^@/) kind[depth] = "skip"
            else { kind[depth] = "rule"; sel[depth] = pre }
        } else if (c == "}") {
            if (depth > 0 && kind[depth] == "rule") emit(file, sel[depth], buf)
            buf = ""
            if (depth > 0) depth--
        } else if (c == ";" && (depth == 0 || kind[depth] != "rule")) {
            buf = ""
        } else {
            buf = buf c
        }
    }
}

function emit(file, sels, decls,    ns, s, nd, d, i, j, p, name) {
    ns = splitsel(sels, s)
    nd = split(decls, d, ";")
    for (j = 1; j <= nd; j++) {
        p = index(d[j], ":")
        if (p == 0) continue
        name = tolower(trim(substr(d[j], 1, p - 1)))
        if (name !~ /^-?-?[a-z][a-z0-9-]*$/) continue
        for (i = 1; i <= ns; i++) print file "\t" s[i] "\t" name
    }
}

function splitsel(str, arr,    n, k, c, par, cur) {
    n = 0
    par = 0
    cur = ""
    for (k = 1; k <= length(str); k++) {
        c = substr(str, k, 1)
        if (c == "(") par++
        else if (c == ")") par--
        if (c == "," && par == 0) { arr[++n] = norm(cur); cur = "" }
        else cur = cur c
    }
    arr[++n] = norm(cur)
    return n
}

function norm(s) {
    gsub(/[ \t\r\n]+/, " ", s)
    gsub(/ ?> ?/, " > ", s)
    return trim(s)
}

function trim(s) {
    sub(/^[ \t\r\n]+/, "", s)
    sub(/[ \t\r\n]+$/, "", s)
    return s
}
