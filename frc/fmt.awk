# The heart of frc fmt: the whole source is read in, split into tokens, and written back with canonical spacing and indentation.
# It changes only the space between tokens, never the tokens themselves; before it prints anything it tokenises its own output and
# checks that the tokens are the very same ones, in the same order, so the program always means what it did.
#
# What it does, for the parts of a line that are Fahr (not a string, a comment or a lang/parse block, which pass through untouched):
#  - indents by the brackets that are open, four spaces a level, and one level more for a line that carries on the one before it (an
#    invariant, a decreases, the rest of an expression) while no ( or [ is open;
#  - puts one space on each side of a binary operator and after , and ;, none just inside ( ) [ ], none before a call's ( or an index's
#    [, none between a unary operator and what it acts on, none around . .. # ## and before ++ --;
#  - leaves the spacing around < > and >> as it was, since whether they open a type's arguments or compare cannot be told here;
#  - collapses a run of two or more blank lines to one, and drops a blank right after { or right before }.
# A line between `// fmt: off` and `// fmt: on`, and a line that holds a block comment or a lang/parse block, is written exactly as it came.
#
# State kept across the helpers (globals): T/K/LN/SP/ML the tokens and their facts, NT their count; UN/TRY which are unary / a try;
# BD/PD the open brace and paren-or-bracket counts; ENDED whether the line before finished a statement; FMTOFF inside a fmt:off run.

BEGIN {
    NT = 0; SRC = ""
    # The keywords that are not values: a ( after one of these groups an expression (so it takes a space), and a - after one is a sign.
    # Type words (i64, bool, str, void, ...), the literals true/false/Undefined, self and free (which is called) are values, so they are not here.
    split("adr alloc and any arena as assert assertive async await break case catch clamp continue decreases default edit else ensures enum " \
          "exists fallthrough for forall gc global goto host if iff impl implies import in invariant is lang lazy match modulo ngc not or over " \
          "panic parse protocol ptr read recursive requires ret return skip spawn strict struct switch throw throws trait try unbound while with", NVK, " ")
    for (k in NVK) NONVAL[NVK[k]] = 1
}
{ line = $0; sub(/\r$/, "", line); SRC = SRC line "\n" }

END {
    split(SRC, SRC_L, "\n"); SRC_split = 1
    tokenize(SRC)
    classify()
    out = render()
    # The safety check: the output must hold the very same tokens as the input. If some file broke that, write nothing and say so.
    for (i = 1; i <= NT; i++) { IT[i] = T[i] }; icount = NT
    tokenize(out)
    ok = (NT == icount)
    if (ok) for (i = 1; i <= NT; i++) if (T[i] != IT[i]) { ok = 0; break }
    if (!ok) exit 3
    printf "%s", out
}

# --- The tokeniser. Fills T[1..NT] with the tokens, K[] their kinds, LN[] the line each starts on, SP[] whether a space came before it,
# and ML[] whether it runs over more than one line. Spaces and newlines between tokens are dropped; they are worked out again on the way out.
function tokenize(s,    n, i, c, c2, q, start, sl, had, rawnext, tok) {
    NT = 0; n = length(s); i = 1; sl = 1; had = 1; rawnext = 0
    while (i <= n) {
        c = substr(s, i, 1)
        if (c == "\n") { sl++; had = 1; i++; continue }
        if (c == " " || c == "\t") { had = 1; i++; continue }
        start = i
        c2 = substr(s, i, 2)
        if (c2 == "//") {
            q = index(substr(s, i), "\n"); q = q ? i + q - 1 : n + 1
            emit(trimr(substr(s, start, q - start)), "comment", sl, had); i = q; had = 0; continue
        }
        if (c2 == "/*") {
            q = index(substr(s, i + 2), "*/"); q = q ? i + 2 + (q - 1) + 2 : n + 1
            tok = substr(s, start, q - start); emit(tok, "comment", sl, had); i = q; sl += nlcount(tok); had = 0; continue
        }
        if (c == "\"" || c == "'" || c == "`") { q = str_end(s, i, c); emit(substr(s, start, q - start), "word", sl, had); i = q; had = 0; continue }
        if (c == "c" && substr(s, i + 1, 1) == "\"") { q = str_end(s, i + 1, "\""); emit(substr(s, start, q - start), "word", sl, had); i = q; had = 0; continue }
        if (c ~ /[0-9]/) { q = num_end(s, i); emit(substr(s, start, q - start), "word", sl, had); i = q; had = 0; continue }
        if (c ~ /[A-Za-z_]/) {
            q = name_end(s, i); tok = substr(s, start, q - start); emit(tok, "word", sl, had); i = q; had = 0
            if (tok == "lang" || tok == "parse") rawnext = 1
            continue
        }
        if (c == "{" && rawnext) { q = raw_end(s, i); tok = substr(s, start, q - start); emit(tok, "raw", sl, had); i = q; sl += nlcount(tok); had = 0; rawnext = 0; continue }
        tok = op_at(s, i); emit(tok, op_kind(tok), sl, had); i += length(tok); had = 0
    }
}

function emit(tok, kind, sl, had) { NT++; T[NT] = tok; K[NT] = kind; LN[NT] = sl; SP[NT] = had; ML[NT] = (index(tok, "\n") > 0) }

function name_end(s, i,    q) {
    q = i
    while (1) {
        while (substr(s, q, 1) ~ /[A-Za-z_0-9]/) q++
        if (substr(s, q, 1) == "-" && substr(s, q + 1, 1) ~ /[A-Za-z_]/) { q++; continue }
        return q
    }
}

function num_end(s, i,    q) {
    q = i
    if (substr(s, i, 2) == "0t") { q = i + 2; while (substr(s, q, 1) ~ /[01_-]/) q++; return q }
    while (substr(s, q, 1) ~ /[0-9A-Fa-fxXbBoO_]/) q++
    if (substr(s, q, 1) == "." && substr(s, q + 1, 1) ~ /[0-9]/) { q++; while (substr(s, q, 1) ~ /[0-9A-Fa-fxX_eEpP]/) q++ }
    return q
}

function str_end(s, i, quote,    q, t, n) {
    n = length(s)
    for (q = i + 1; q <= n; q++) { t = substr(s, q, 1); if (t == "\\") { q++; continue }; if (t == "\n" && quote != "`") return q; if (t == quote) return q + 1 }
    return n + 1
}

function raw_end(s, i,    q, d, n, t) {
    n = length(s); d = 0
    for (q = i; q <= n; q++) { t = substr(s, q, 1); if (t == "{") d++; else if (t == "}") { d--; if (d == 0) return q + 1 } }
    return n + 1
}

function op_at(s, i,    f4, f3, f2) {
    f4 = substr(s, i, 4); if (f4 == "<==>") return f4
    f3 = substr(s, i, 3); if (f3 == "<<|" || f3 == "|>>" || f3 == "==>" || f3 == "...") return f3
    f2 = substr(s, i, 2)
    if (f2 == "==" || f2 == "!=" || f2 == "<=" || f2 == ">=" || f2 == "&&" || f2 == "||" || f2 == "++" || f2 == "--" || \
        f2 == "->" || f2 == "=>" || f2 == ".." || f2 == "<<" || f2 == ">>" || f2 == "##") return f2
    return substr(s, i, 1)
}

function op_kind(tok) {
    if (tok == "(" || tok == "[" || tok == "{") return "open"
    if (tok == ")" || tok == "]" || tok == "}") return "close"
    if (tok == ",") return "comma"
    if (tok == ";") return "semi"
    if (tok == "." || tok == "..") return "dot"
    if (tok == "#" || tok == "##") return "hash"
    if (tok == "@") return "at"
    return "op"
}

# --- Which - ! ~ * & are unary, which ? is a try.
function classify(    i, p) {
    for (i = 1; i <= NT; i++) {
        UN[i] = 0; TRY[i] = 0
        if (T[i] == "!" || T[i] == "~") { UN[i] = 1; continue }
        if (T[i] == "-" || T[i] == "*" || T[i] == "&") { p = prevsig(i); UN[i] = (p == 0 || !value_end(p)) ? 1 : 0; continue }
        if (T[i] == "?") TRY[i] = is_try(i)
    }
}

function prevsig(i,    j) { for (j = i - 1; j >= 1; j--) if (K[j] != "comment") return j; return 0 }
function nextsig(i,    j) { for (j = i + 1; j <= NT; j++) if (K[j] != "comment") return j; return 0 }

function value_end(p,    t, k) {
    t = T[p]; k = K[p]
    if (t == ")" || t == "]") return 1
    if (k == "word") return (t ~ /^[A-Za-z_]/ && (t in NONVAL)) ? 0 : 1
    return 0
}

# Whether a line whose first token is tok/kind carries on the line before it (a contract clause, a word operator, or a binary operator).
function is_cont_first(tok, kind) {
    if (kind == "dot") return 1
    if (kind == "word") return (tok == "requires" || tok == "ensures" || tok == "decreases" || tok == "invariant" || \
                                tok == "and" || tok == "or" || tok == "implies" || tok == "iff" || tok == "as" || tok == "is" || tok == "in")
    if (kind == "op") return (tok == "+" || tok == "-" || tok == "/" || tok == "%" || tok == "==" || tok == "!=" || \
                              tok == "<=" || tok == ">=" || tok == "<<" || tok == ">>" || tok == "<<|" || tok == "|>>" || \
                              tok == "&&" || tok == "||" || tok == "|" || tok == "^" || tok == "==>" || tok == "<==>" || \
                              tok == "=>" || tok == "?" || tok == ":")
    return 0
}

function is_try(i,    nx, t, k) {
    nx = nextsig(i); if (nx == 0) return 1
    t = T[nx]; k = K[nx]
    if (k == "semi" || k == "comma" || k == "dot") return 1
    if (t == ")" || t == "]") return 1
    if (k == "op" && t != "-" && t != "!" && t != "~" && t != "*" && t != "&") return 1
    return 0
}

function is_angle(t) { return (t == "<" || t == ">" || t == ">>") }

# --- Writing the tokens back out, line by line.
function render(    out, i, L, E, span, j, e2, firstTok, firstK, cont, lead, ind, lineAt, line, verb, blanks, prevE, prevOpen, mark) {
    out = ""; BD = 0; PD = 0; FMTOFF = 0; prevE = 0; prevOpen = 0; i = 1
    while (i <= NT) {
        L = LN[i]; firstTok = T[i]; firstK = K[i]; lineAt = (firstK == "at")
        # Extent of this logical line, following any multiline token to its end.
        E = L; j = i
        while (j <= NT && LN[j] <= E) { if (ML[j]) { e2 = LN[j] + nlcount(T[j]); if (e2 > E) E = e2 }; j++ }
        span = j - 1

        # Blank lines before this one.
        if (prevE > 0) {
            blanks = L - prevE - 1
            if (blanks > 0 && !prevOpen && firstTok != "}" && firstK != "close") out = out "\n"
        }

        verb = FMTOFF || has_ml(i, span)
        mark = (firstK == "comment") ? fmtmark(firstTok) : ""

        if (verb) {
            line = src_lines(L, E)
            out = out line "\n"
        } else {
            cont = (PD == 0 && is_cont_first(firstTok, firstK)) ? 1 : 0
            lead = 0; j = i
            while (j <= span && K[j] == "close") { lead++; j++ }
            ind = BD + PD + cont - lead; if (ind < 0) ind = 0
            line = indent(ind)
            for (j = i; j <= span; j++) { if (j > i) line = line gap_between(j - 1, j, lineAt, i); line = line T[j] }
            out = out trimr(line) "\n"
        }

        for (j = i; j <= span; j++) depth_update(j)
        prevOpen = line_opens(i, span)
        prevE = E
        if (mark == "off") FMTOFF = 1
        else if (mark == "on") FMTOFF = 0
        i = span + 1
    }
    return out
}

function has_ml(a, b,    j) { for (j = a; j <= b; j++) if (ML[j]) return 1; return 0 }

function depth_update(j,    t) {
    t = T[j]
    if (t == "{") BD++
    else if (t == "(" || t == "[") PD++
    else if (t == "}") { if (BD > 0) BD-- }
    else if (t == ")" || t == "]") { if (PD > 0) PD-- }
}

function line_opens(a, b,    j, last) { last = 0; for (j = a; j <= b; j++) if (K[j] != "comment") last = j; return (last && T[last] == "{") }

function gap_between(p, c, lineAt, lineStart,    pk, ck, pt, ct) {
    pk = K[p]; ck = K[c]; pt = T[p]; ct = T[c]
    if (ck == "comma" || ck == "semi") return ""
    if (ct == ")" || ct == "]") return ""             # nothing just inside ( ) and [ ] ...
    if (pt == "(" || pt == "[") return ""
    if (ct == "++" || ct == "--") return ""
    if (pk == "dot" || ck == "dot") return ""
    if (pk == "hash" || ck == "hash") return ""
    if (pk == "at") return ""
    if (ct == "...") return ""
    if (ct == "?" && TRY[c]) return ""
    if (is_angle(pt) || is_angle(ct)) return SP[c] ? " " : ""
    if (ct == "(") { if (lineAt && p == lineStart + 1) return " "; return value_end(p) ? "" : " " }
    if (ct == "[") return value_end(p) ? "" : " "
    if (UN[p]) return ""
    if (ct == ":" && label_colon(c, lineStart)) return ""
    return " "
}

function label_colon(c, lineStart) { return (c == lineStart + 1 && K[lineStart] == "word" && T[lineStart] ~ /^[A-Za-z_]/) }

# "off" or "on" if tok is a lone fmt marker, else "".
function fmtmark(tok,    t) {
    t = tok; gsub(/[ \t]/, "", t)
    if (t == "//fmt:off" || t == "//fmt:off:") return "off"
    if (t == "//fmt:on" || t == "//fmt:on:") return "on"
    return ""
}

function indent(n,    s) { s = ""; while (n-- > 0) s = s "    "; return s }
function trimr(s) { sub(/[ \t]+$/, "", s); return s }
function nlcount(s,    t) { t = s; return gsub(/\n/, "\n", t) }

# Source lines a..b (1-based) joined by newlines, each with trailing spaces trimmed.
function src_lines(a, b,    i, out, ln) { out = ""; for (i = a; i <= b; i++) { ln = SRC_L[i]; sub(/[ \t]+$/, "", ln); out = out (i > a ? "\n" : "") ln } return out }
