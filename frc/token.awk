# What report.awk, fixes.awk and fix.awk share: tokens, words, and how far apart two words are.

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

function is_word(s) { return s ~ /^[A-Za-z_][A-Za-z_0-9]*$/ }

# Where the word before byte p of s starts, or 0 if what is before p, past spaces, is not a word.
function word_before(s, p,    q) {
    q = p - 1
    while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
    if (q < 1 || substr(s, q, 1) !~ /[A-Za-z_0-9]/) return 0
    while (q > 1 && substr(s, q - 1, 1) ~ /[A-Za-z_0-9]/) q--
    return substr(s, q, 1) ~ /[0-9]/ ? 0 : q
}

# How many letters have to change, go, come or swap places to make a into b.
function distance(a, b,    la, lb, i, j, d, cost, x) {
    la = length(a); lb = length(b)
    if (la - lb > 3 || lb - la > 3) return 99
    for (i = 0; i <= la; i++) d[i, 0] = i
    for (j = 0; j <= lb; j++) d[0, j] = j
    for (i = 1; i <= la; i++)
        for (j = 1; j <= lb; j++) {
            cost = substr(a, i, 1) == substr(b, j, 1) ? 0 : 1
            x = d[i - 1, j] + 1
            if (d[i, j - 1] + 1 < x) x = d[i, j - 1] + 1
            if (d[i - 1, j - 1] + cost < x) x = d[i - 1, j - 1] + cost
            if (i > 1 && j > 1 && substr(a, i, 1) == substr(b, j - 1, 1) && substr(a, i - 1, 1) == substr(b, j, 1) && d[i - 2, j - 2] + 1 < x) x = d[i - 2, j - 2] + 1
            d[i, j] = x
        }
    return d[la, lb]
}

# How far a word may be from another to be taken for a misspelling of it.
function near(a, b,    n) {
    n = length(a) < length(b) ? length(a) : length(b)
    if (n < 3) return 0
    return distance(a, b) <= (n <= 3 ? 1 : n <= 6 ? 2 : 3)
}

# Fahr's words, from the grammar, and the integer types: KEYWORD[word] is 1. grammar is docs/grammar.md.
function load_keywords(grammar,    l, n, i, w, on) {
    while ((getline l < grammar) > 0) {
        if (l ~ /\*\*Keywords:\*\* `/) { on = 1; sub(/.*\*\*Keywords:\*\* `/, "", l) }
        if (on) {
            if (index(l, "`")) { sub(/`.*/, "", l); on = 2 }
            n = split(l, w, " ")
            for (i = 1; i <= n; i++) KEYWORD[w[i]] = 1
            if (on == 2) break
        }
    }
    close(grammar)
    n = split("i8 i16 i32 i64 u8 u16 u32 u64", w, " ")
    for (i = 1; i <= n; i++) KEYWORD[w[i]] = 1
    # Words of other languages, and the Fahr that says the same.
    FOREIGN["null"] = "Undefined"; FOREIGN["nil"] = "Undefined"; FOREIGN["None"] = "Undefined"
    FOREIGN["elif"] = "else if"; FOREIGN["elsif"] = "else if"; FOREIGN["int"] = "i64"; FOREIGN["long"] = "i64"; FOREIGN["short"] = "i16"
    FOREIGN["char"] = "u8"; FOREIGN["byte"] = "u8"; FOREIGN["boolean"] = "bool"; FOREIGN["True"] = "true"; FOREIGN["False"] = "false"
    FOREIGN["let"] = ""; FOREIGN["var"] = ""; FOREIGN["auto"] = ""; FOREIGN["const"] = ""; FOREIGN["fn"] = ""; FOREIGN["func"] = ""; FOREIGN["function"] = ""; FOREIGN["def"] = ""
}

# The Fahr word that w is a misspelling of, "-" for a word of another language that Fahr has no word for, or "".
function keyword_for(w,    k, best, d, bd) {
    if (w in FOREIGN) return FOREIGN[w] == "" ? "-" : FOREIGN[w]
    if (w in KEYWORD) return ""
    bd = 99
    for (k in KEYWORD) if (near(w, k) && ((d = distance(w, k)) < bd || d == bd && k < best)) { bd = d; best = k }
    for (k in FOREIGN) if (FOREIGN[k] != "" && near(w, k) && ((d = distance(w, k)) < bd || d == bd && FOREIGN[k] < best)) { bd = d; best = FOREIGN[k] }
    return best
}
