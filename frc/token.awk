# What report.awk and fix.awk share.

# How many bytes the token at byte p of s has: a name or a number, a text, a sign of two, or one.
function token_len(s, p,    c, q, t) {
    c = substr(s, p, 1)
    if (c == "") return 1
    if (c ~ /[A-Za-z_0-9]/) { q = p; while (substr(s, q, 1) ~ /[A-Za-z_0-9]/) q++; return q - p }
    if (c == "\"" || c == "'" || c == "`") {
        for (q = p + 1; q <= length(s); q++) {
            t = substr(s, q, 1)
            if (t == "\\") { q++; continue }
            if (t == c) return q - p + 1
        }
        return length(s) - p + 1
    }
    t = substr(s, p, 2)
    if (t ~ /^(==|!=|<=|>=|&&|\|\||\+\+|--|->|\.\.|<<|>>|\/\/|\/\*)$/) return 2
    return 1
}
