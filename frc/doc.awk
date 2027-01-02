# doc.awk -- a Markdown API reference from a Fahr source or interface file.
#
# Reads the source on standard input. It tracks brace depth on a view with /* */ and //
# comments blanked, so that the braces of a struct or a function body are counted and those
# in a comment are not, and takes each top-level declaration whole, by its original text.
# A declaration is a body one (struct, enum, function) if a { comes before any top-level ; ,
# and then runs to the brace that closes it; otherwise (global, host, import) it runs to its
# first top-level ; , and a label @NAME (...) to where its parentheses balance.
#
# For each it prints the name, the signature as it is written, and, for a function, the
# requires, ensures, invariant and decreases clauses that stand in its header -- the
# machine-checked contract, the part of the documentation frc can vouch for.
#
# A doc-comment block (lines that start with ///, or //! for the file) right above a
# declaration, with no blank line between, is its description. frc keeps comments out of the
# tree, so they are read here from the source. -v nodoc=1 leaves them out.
#
# -v title=NAME names the file in the heading. -v json=1 writes one object a declaration.

function trim(s) { gsub(/^[ \t]+/, "", s); gsub(/[ \t]+$/, "", s); return s }

# Line i with /* */ and // comments blanked (spaces), carrying /* */ state in CM.
function stripped(i,    s, out, c, c2, j) {
    s = raw[i]; out = ""; j = 1
    while (j <= length(s)) {
        c = substr(s, j, 1); c2 = substr(s, j, 2)
        if (CM) { if (c2 == "*/") { CM = 0; out = out "  "; j += 2; continue } out = out " "; j++; continue }
        if (c2 == "/*") { CM = 1; out = out "  "; j += 2; continue }
        if (c2 == "//") break
        out = out c; j++
    }
    return out
}

function first_word(s) { s = trim(s); if (substr(s, 1, 1) == "@") return "@"; if (match(s, /^[A-Za-z_][A-Za-z0-9_]*/)) return substr(s, 1, RLENGTH); return "" }

{ raw[NR] = $0 }

END {
    n = NR
    CM = 0
    for (i = 1; i <= n; i++) strp[i] = stripped(i)

    i = 1; nd = 0; pend_from = 0
    while (i <= n) {
        t = trim(strp[i])
        if (t == "") {
            if (trim(raw[i]) == "") pend_from = 0            # a blank line breaks a doc block
            else if (raw[i] ~ /^[ \t]*\/\/!/) { s = raw[i]; sub(/^[ \t]*\/\/![ ]?/, "", s); filedoc[++nfd] = s }  # //! file-level
            else if (raw[i] ~ /^[ \t]*\/\/\//) { if (!pend_from) pend_from = i; pend_to = i }  # /// decl doc
            else pend_from = 0                               # a plain comment breaks it
            i++; continue
        }
        start = i; w = first_word(strp[i])

        # Decide kind and find the end.
        d = 0; isbody = -1; endline = 0; par = 0; seenpar = 0
        for (j = start; j <= n && !endline; j++) {
            s = strp[j]
            for (k = 1; k <= length(s); k++) {
                ch = substr(s, k, 1)
                if (ch == "(") { par++; seenpar = 1 }
                else if (ch == ")") par--
                else if (ch == "{") { if (isbody == -1) isbody = 1; d++ }
                else if (ch == "}") { d--; if (isbody == 1 && d == 0) { endline = j; break } }
                else if (ch == ";") { if (isbody == -1 && d == 0) { isbody = 0; endline = j; break } }
            }
            # A label (starts with @) has neither { nor ; : it ends where its parens balance.
            if (!endline && isbody == -1 && w == "@" && seenpar && par == 0) { endline = j; break }
        }
        if (isbody == -1 && w == "@" && !seenpar) endline = start   # a bare @NAME
        if (!endline) endline = n

        nd++
        D_start[nd] = start; D_end[nd] = endline; D_word[nd] = w; D_body[nd] = (isbody == 1)
        D_doc_from[nd] = pend_from; D_doc_to[nd] = pend_to
        pend_from = 0
        i = endline + 1
    }
    emit()
}

# The declaration's text joined, original, with comments kept out at the ends but body intact.
function decltext(i,    j, out) { out = ""; for (j = D_start[i]; j <= D_end[i]; j++) out = out (out == "" ? "" : "\n") raw[j]; return out }

# Offset (line,col) of the first top-level { in the declaration, else 0.
function brace_line(i,    j) { for (j = D_start[i]; j <= D_end[i]; j++) if (index(strp[j], "{")) return j; return 0 }

# The signature: for a body decl, the text before its opening { and before any contract
# clause; otherwise the whole declaration without a trailing ; . Comment-free (from strp),
# one line, spaces squeezed.
function sigtext(i,    j, out, s, bl, cut) {
    bl = D_body[i] ? brace_line(i) : 0
    out = ""
    for (j = D_start[i]; j <= D_end[i]; j++) {
        s = strp[j]
        if (bl && j == bl) { cut = index(strp[j], "{"); if (cut > 0) s = substr(strp[j], 1, cut - 1) }
        if (trim(s) ~ /^(requires|ensures|invariant|decreases)([ \t(]|$)/) break
        out = out " " trim(s)
        if (bl && j == bl) break
    }
    out = trim(out); gsub(/[ \t]+/, " ", out); sub(/;[ \t]*$/, "", out)
    return trim(out)
}

function clauses(i, arr,    j, s, nc, bl, cut) {
    nc = 0; bl = D_body[i] ? brace_line(i) : 0
    for (j = D_start[i]; j <= D_end[i]; j++) {
        s = trim(strp[j])
        if (bl && j == bl) { cut = index(strp[j], "{"); if (cut > 0) s = trim(substr(strp[j], 1, cut - 1)) }
        if (s ~ /^(requires|ensures|invariant|decreases)([ \t(]|$)/) { gsub(/[ \t]+/, " ", s); arr[++nc] = s }
        if (bl && j == bl) break
    }
    return nc
}

function docblock(i, arr,    j, nc, s) {
    nc = 0
    if (!D_doc_from[i] || nodoc) return 0
    for (j = D_doc_from[i]; j <= D_doc_to[i]; j++) { s = raw[j]; sub(/^[ \t]*\/\/[\/!][ ]?/, "", s); arr[++nc] = s }
    return nc
}

function kind_of(i,    w, s) {
    w = D_word[i]
    if (w == "struct") return "struct"
    if (w == "enum") return "enum"
    if (w == "host") return "host"
    if (w == "import") return "import"
    if (w == "@") return "label"
    # A function has parameters, whether or not it has a body (an interface declares it with none).
    if (sigtext(i) ~ /\(/) return "function"
    return "global"
}

function name_of(i,    s, w, t, nm) {
    s = sigtext(i); w = D_word[i]
    if (w == "@") { if (match(s, /@[A-Za-z0-9_]+/)) return substr(s, RSTART, RLENGTH); return s }
    if (w == "struct" || w == "enum") { t = s; sub(/^(struct|enum)[ \t]+/, "", t); sub(/[ \t{(].*/, "", t); return t }
    if (w == "import") { t = s; sub(/^import[ \t]+/, "", t); sub(/[ \t{;].*/, "", t); return t }
    # A generic function has its type parameters, as pick<T>, between its name and the (.
    # throws(T, U) in front of it is not the name, so it is taken out first.
    if (s ~ /\(/) { t = s; gsub(/throws[ \t]*\([^()]*\)/, "", t); sub(/\(.*/, "", t); sub(/[ \t]*<[^<>]*>[ \t]*$/, "", t); if (match(t, /[A-Za-z_][A-Za-z0-9_]*[ \t]*$/)) return trim(substr(t, RSTART, RLENGTH)) }
    t = s; sub(/[ \t]*[=;].*/, "", t); if (match(t, /[A-Za-z_][A-Za-z0-9_]*[ \t]*$/)) return trim(substr(t, RSTART, RLENGTH))
    return ""
}

# The text between the outermost { and } of a declaration, comment-free (from strp), as one
# line. For a struct/enum it is the fields; for a global block it is the globals.
function body_inner(i,    all, j, a, b) {
    all = ""; for (j = D_start[i]; j <= D_end[i]; j++) all = all " " strp[j]
    a = index(all, "{"); if (!a) return ""
    b = lastindex(all, "}"); if (!b || b <= a) b = length(all) + 1
    all = substr(all, a + 1, b - a - 1); gsub(/[ \t]+/, " ", all)
    return all
}

# The name a single global/field declaration text introduces (identifier before = or end).
function decl_name(s,    t) { t = s; sub(/[ \t]*[=].*/, "", t); t = trim(t); if (match(t, /[A-Za-z_][A-Za-z0-9_]*$/)) return substr(t, RSTART, RLENGTH); return "" }

function lastindex(s, c,    p, last) { last = 0; p = 0; while ((p = index(substr(s, last + 1), c)) > 0) last = last + p; return last }

function emit() {
    if (json) { emit_json(); return }
    print "# API reference" (title ? " - " title : "")
    print ""
    if (nfd && !nodoc) { for (fi = 1; fi <= nfd; fi++) print filedoc[fi]; print "" }
    emit_group("Constants", "label")
    emit_group("Imports", "import")
    emit_group("Structs", "struct")
    emit_group("Enums", "enum")
    emit_group("Globals", "global")
    emit_group("Host capabilities", "host")
    emit_group("Functions", "function")
    if (nd == 0) print "_This file declares nothing._"
}

function emit_group(heading, kind,    i, first, nm, nc, ci, dc, inner, m, parts) {
    first = 0
    for (i = 1; i <= nd; i++) {
        if (kind_of(i) != kind) continue
        # A global { ... } block is expanded into one entry per global it declares.
        if (kind == "global" && D_word[i] == "global" && D_body[i]) {
            inner = body_inner(i); m = split(inner, parts, ";")
            for (ci = 1; ci <= m; ci++) {
                if (trim(parts[ci]) == "") continue
                if (!first) { print "## " heading; print ""; first = 1 }
                nm = decl_name(trim(parts[ci]))
                print "### " (nm == "" ? "(global)" : nm)
                print "```fahr"; print trim(parts[ci]) ";"; print "```"; print ""
            }
            continue
        }
        if (!first) { print "## " heading; print ""; first = 1 }
        nm = name_of(i)
        print "### " (nm == "" ? "(anonymous)" : nm)
        dc = docblock(i, DOC)
        if (dc) { for (ci = 1; ci <= dc; ci++) print DOC[ci]; print "" }
        print "```fahr"
        if (kind == "struct" || kind == "enum") {
            print sigtext(i) " {"
            inner = body_inner(i)
            m = split(inner, parts, ";")
            for (ci = 1; ci <= m; ci++) if (trim(parts[ci]) != "") print "    " trim(parts[ci]) ";"
            print "}"
        } else {
            print sigtext(i)
        }
        print "```"
        nc = clauses(i, CL)
        if (nc) { for (ci = 1; ci <= nc; ci++) print "- `" CL[ci] "`" }
        print ""
    }
}

function emit_json(    i, nm, nc, ci, dc, s) {
    for (i = 1; i <= nd; i++) {
        nm = name_of(i)
        printf "{\"kind\":\"%s\",\"name\":%s,\"signature\":%s", kind_of(i), jstr(nm), jstr(sigtext(i))
        nc = clauses(i, CL); printf ",\"contracts\":["
        for (ci = 1; ci <= nc; ci++) printf "%s%s", (ci > 1 ? "," : ""), jstr(CL[ci])
        printf "]"
        dc = docblock(i, DOC); printf ",\"doc\":"
        if (dc) { s = ""; for (ci = 1; ci <= dc; ci++) s = s (ci > 1 ? "\n" : "") DOC[ci]; printf "%s", jstr(s) } else printf "null"
        print "}"
    }
}

function jstr(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); gsub(/\t/, "\\t", s); gsub(/\n/, "\\n", s); return "\"" s "\"" }
