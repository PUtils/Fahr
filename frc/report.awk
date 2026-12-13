# Writes frc's messages in the long form, or as they are in the short one. Other lines go through as they are.
#
#   awk -f token.awk -f fixes.awk -f report.awk -v form=long -v table=frc/reports.txt -v grammar=docs/grammar.md -v config=PATH -v self=frc
#
# wide keeps, in the short form, where what each message is about ends, as frc gives it. form is long or short, or fix, for frc fix: the first error, as its path, line, column and text, with the byte 037 between them, and then a line for
# its fix, as fix, the action and its argument, or one for each choice, as choose, the action, the argument and what it does.
#
# A message is path:line:column: error: text, or the same with warning, and in assembly it starts with "; ". The long form takes the line from the
# file, and what else it says from the table: see reports.txt. config is the project's fahr.config, or empty if it has none.
BEGIN {
    rule = "-------------------"
    n = 0
    while ((getline l < table) > 0) {
        if (l ~ /^when /) {
            if (!inwhen) n++
            inwhen = 1
            whens[++w] = substr(l, 6); whenof[w] = n
            continue
        }
        inwhen = 0
        if (l ~ /^code /) code[n] = substr(l, 6)
        else if (l ~ /^cut /) cut[n] = unquote(substr(l, 5))
        else if (l ~ /^because /) because[n] = substr(l, 9)
        else if (l ~ /^lead /) lead[n] = unquote(substr(l, 6))
        else if (l ~ /^fix /) fix[n] = substr(l, 5)
        else if (l ~ /^choose /) chooses[n] = chooses[n] "\n" substr(l, 8)
        else if (l ~ /^suggest /) suggest[n] = substr(l, 9)
        else if (l ~ /^first$/) first_place[n] = 1
        else if (l ~ /^config /) conf[n] = substr(l, 8)
        else if (l ~ /^do /) dos[n] = dos[n] "\n" substr(l, 4)
        else if (l ~ /^ignore /) ignore[n] = substr(l, 8)
        else if (l ~ /^see /) {
            s = substr(l, 5); k = index(s, " = ")
            see[n] = see[n] (see[n] == "" ? "" : ", ") substr(s, 1, k - 1) " (" substr(s, k + 3) ")"
            see_label[n, ++sees[n]] = substr(s, 1, k - 1); see_path[n, sees[n]] = substr(s, k + 3)
        }
    }
    close(table)
    if (grammar != "") load_keywords(grammar)
    # frc as it was called, so that what the report says to run can be run as it is
    if (self == "") self = "frc"
    if (fixer == "") fixer = self " fix"
    told = 0
    # Colour, where the launcher asks for it: errors red, warnings yellow, notes cyan.
    # Errors red, warnings yellow, notes cyan, the caret under the place purple, what can be done green, and the rest in the terminal's own
    # colour.
    ERROR = "31"; WARNING = "33"; NOTE = "36"; MARK = "35"; HINT = "32"; BOLD = "1"; DIM = "2"; ESC = sprintf("%c", 27)
    BODY = ""
}

function paint(s, code) { return colour && s != "" && code != "" ? ESC "[" code "m" s ESC "[0m" : s }
function prose(s) { return paint(s, BODY) }
function strong(s) { return paint(s, BOLD (BODY != "" ? ";" BODY : "")) }
# A line of what can be done
function hint(s) { return paint("* " s, HINT) }

# A short message with its kind in colour, and what is before it in bold.
function short_paint(l, mark, code,    k) {
    k = index(l, mark)
    if (!k) return l
    return strong(substr(l, 1, k - 1) ":") " " paint(substr(mark, 3, length(mark) - 4) ":", BOLD ";" code) " " prose(substr(l, k + length(mark)))
}

function unquote(s) { gsub(/^"|"$/, "", s); return s }

# Which entry of the table a message has, or 0.
function entry(text,    i) {
    for (i = 1; i <= w; i++) if (index(text, whens[i])) return whenof[i]
    return 0
}

function upper(s) { return toupper(substr(s, 1, 1)) substr(s, 2) }

# Reads a file into src_[path, i], once, and gives how many lines it has.
function load(path,    l, i) {
    if (!(path in nlines)) {
        i = 0
        while ((getline l < path) > 0) { sub(/\r$/, "", l); src_[path, ++i] = l }
        close(path)
        nlines[path] = i
    }
    return nlines[path]
}

function line_of(path, want) {
    load(path)
    return ((path, want) in src_) ? src_[path, want] : ""
}

# Spaces under the first n bytes of s, with a tab under a tab. A byte that continues a character in UTF-8 takes no room.
function under(s, n,    i, c, out) {
    out = ""
    for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (c == "\t") out = out "\t"
        else if (c < "\200" || c > "\277") out = out " "
    }
    return out
}

function marks(s, p, n, m,    i, c, out) {
    out = ""
    for (i = p; i < p + n; i++) {
        c = substr(s, i, 1)
        if (c == "" || c < "\200" || c > "\277") out = out m
    }
    return out
}

# The place where the word w is first in the file, before line r and byte c, as "line byte", or "".
function first_of(path, w, r, c,    i, s, p, q, from) {
    for (i = 1; i <= r; i++) {
        s = line_of(path, i)
        from = 1
        while ((p = index(substr(s, from), w)) > 0) {
            q = from + p - 1
            if (i == r && q >= c) return ""
            if ((q == 1 || substr(s, q - 1, 1) !~ /[A-Za-z_0-9]/) && substr(s, q + length(w), 1) !~ /[A-Za-z_0-9]/) return i " " q
            from = q + 1
        }
    }
    return ""
}

# Each word in the file, other than at line r and byte c: WORDS[word] is the first line it is on.
function words_of(path, r, c,    i, s, p, t, m) {
    delete WORDS
    m = load(path)
    for (i = 1; i <= m; i++) {
        s = src_[path, i]
        for (p = 1; p <= length(s); p += t) {
            t = token_len(s, p)
            if (substr(s, p, 2) == "//") break
            if (i == r && p == c) continue
            if (is_word(substr(s, p, t)) && substr(s, p, 1) !~ /[0-9]/ && !(substr(s, p, t) in WORDS)) WORDS[substr(s, p, t)] = i
        }
    }
}

# The choices for an error: those in the table, and those that a misspelled word gives. Each is nch, ch_action, ch_arg and ch_label.
# Notes about the words go to notes.
function choices(e, path, r, c,    m, items, i, s, k, a, bad, best, bd, d, x, kw, p, before) {
    nch = 0; notes = ""; likely = ""
    m = split(substr(chooses[e], 2), items, "\n")
    for (i = 1; i <= m; i++) {
        s = items[i]; k = index(s, " = ")
        a = substr(s, 1, k - 1)
        ch_label[++nch] = substr(s, k + 3)
        ch_action[nch] = a; ch_arg[nch] = ""
        if ((k = index(a, " ")) > 0) { ch_action[nch] = substr(a, 1, k - 1); ch_arg[nch] = unquote(substr(a, k + 1)) }
    }
    s = line_of(path, r)
    if (suggest[e] == "names") {
        bad = substr(s, c, token_len(s, c))
        if (!is_word(bad)) return
        words_of(path, r, c)
        if (bad in WORDS) notes = notes "\n" bad " is on line " WORDS[bad] " too, and is not known here: a name is known only after where it is declared, and to the end of the braces around that"
        bd = 99
        for (x in WORDS) if (x != bad && !(x in KEYWORD) && near(bad, x) && ((d = distance(bad, x)) < bd || d == bd && x < best)) { bd = d; best = x }
        if (best != "") { ch_action[++nch] = "rename"; ch_arg[nch] = best; ch_label[nch] = "write " best ", which is on line " WORDS[best] }
        kw = keyword_for(bad)
        if (kw != "" && kw != "-" && kw != best) { ch_action[++nch] = "rename"; ch_arg[nch] = kw; ch_label[nch] = "write " kw ", which is a word of Fahr" }
        if (kw == "-") notes = notes "\n" foreign(bad)
    } else if (suggest[e] == "words") {
        # A word at the error, or before it on its line or the two above, may be a misspelled word of Fahr. The nearest come first.
        for (i = r; i >= 1 && i >= r - 2 && nch < 3; i--) {
            s = line_of(path, i)
            m = 0
            for (p = 1; p <= length(s); p += k) {
                k = token_len(s, p)
                if (substr(s, p, 2) == "//" || i == r && p > c) break
                if (is_word(substr(s, p, k))) found[++m] = substr(s, p, k)
            }
            for (; m >= 1 && nch < 3; m--) {
                bad = found[m]
                if (bad in seen_ || times(path, bad) > 1) continue
                seen_[bad] = 1
                if ((kw = keyword_for(bad)) == "") continue
                if (kw == "-") { notes = notes "\n" foreign(bad); continue }
                ch_action[++nch] = "respell"; ch_arg[nch] = bad " " kw; ch_label[nch] = "write " kw " in place of " bad
                likely = likely misspelled(bad, kw)
            }
        }
        delete seen_
    }
}

function misspelled(w, kw) {
    return " " w " is no word of Fahr, and looks like " kw ", so frc took it for a name, and what follows a name here does not fit."
}

# How many times the word w is in the file: a word that is there more than once is a name, and not a misspelling.
function times(path, w,    i, m, s, p, k, t) {
    if (!(path in counted_)) {
        counted_[path] = 1
        m = load(path)
        for (i = 1; i <= m; i++) {
            s = src_[path, i]
            for (p = 1; p <= length(s); p += k) {
                k = token_len(s, p)
                if (substr(s, p, 2) == "//") break
                if (is_word(substr(s, p, k))) TIMES[path, substr(s, p, k)]++
            }
        }
    }
    return TIMES[path, w] + 0
}

function foreign(w) {
    if (w ~ /^(let|var|auto|const)$/) return "Fahr has no " w ": a declaration starts with its type, as in panic i64 x = 1;"
    return "Fahr has no " w ": a function starts with gc or ngc and its type, as in ngc void f() { }"
}

# The lines from r, byte c, to er, byte ec, each with carets under what is in the span. Of more than four lines, the first two and the last
# are shown.
function show_span(path, r, c, er, ec, label, w0,    i, s, from, to, w, line, j, nto) {
    w = length(er)
    if (w0 > w) w = w0
    for (i = r; i <= er; i++) {
        if (er - r > 3 && i == r + 2) { print under("", w) " ..."; i = er - 1; continue }
        s = line_of(path, i)
        from = i == r ? c : 1
        if (i > r) while (substr(s, from, 1) ~ /[ \t]/) from++
        to = i == er ? ec : length(s)
        if (i < er) while (to > from && substr(s, to, 1) ~ /[ \t]/) to--
        if (to < from) to = from
        print prose(sprintf("%" w "s", i) " " s)
        line = under(s, from - 1) marks(s, from, to - from + 1, "^")
        # The notes about other places on the line of an error that has only that line: - under them, and what they say below.
        if (r == er) for (j = 1; j <= nn; j++) if (nr[j] == r && nc[j] != c) {
            nto = ner[j] == r && nec[j] >= nc[j] ? nec[j] : nc[j] + token_len(s, nc[j]) - 1
            while (length(line) < nto) line = line " "
            line = substr(line, 1, nc[j] - 1) marks(s, nc[j], nto - nc[j] + 1, "-") substr(line, nto + 1)
        }
        print under(sprintf("%" w "s", i) " ", w + 1) paint(line, BOLD ";" MARK) (i == er && label != "" ? " " paint(label, NOTE) : "")
        if (r == er) for (j = 1; j <= nn; j++) if (nr[j] == r && nc[j] != c) print under(sprintf("%" w "s", i) " ", w + 1) under(s, nc[j] - 1) paint(nt[j], NOTE)
    }
}

# What a change would write: its lines, each as "number | line", one under another, or "" if it cannot be made.
function preview(path, r, c, t, action, arg,    m, i, out, f, w) {
    delete lines
    m = load(path)
    for (i = 1; i <= m; i++) lines[i] = src_[path, i]
    count = m; row = r; col = c; text = t
    if (!apply(action, arg)) return ""
    # Where lines come in or go, those after them are not shown: the first that changed, the new ones, and one line after them.
    out = ""
    for (f = 1; f <= count && f <= m && lines[f] == src_[path, f]; f++);
    w = length(count)
    for (i = 1; i <= count; i++) {
        if (count == m ? lines[i] == src_[path, i] : i < f || i > f + (count > m ? count - m : 0)) continue
        out = out "\n" "      " sprintf("%" w "s", i) " | " lines[i]
    }
    return out
}

# ---- JSON: one object a line for each error and warning, for editors ----

function q(s) {
    gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); gsub(/\t/, "\\t", s); gsub(/\r/, "\\r", s); gsub(/[\001-\037]/, "", s)
    return "\"" s "\""
}

# What a change does to the file, as the line it starts at, how many lines it takes out, and the lines it puts in their place, or "".
function edits(action, arg,    m, i, f, g, out) {
    delete lines
    m = load(path)
    for (i = 1; i <= m; i++) lines[i] = src_[path, i]
    count = m; row = r0; col = c0; text = msg; erow = er0; ecol = ec0
    if (!apply(action, arg)) return ""
    for (f = 1; f <= count && f <= m && lines[f] == src_[path, f]; f++);
    for (g = 0; count - g >= f && m - g >= f && lines[count - g] == src_[path, m - g]; g++);
    out = "{\"line\":" f ",\"remove\":" (m - g - f + 1) ",\"insert\":["
    for (i = f; i <= count - g; i++) out = out (i > f ? "," : "") q(lines[i])
    return out "]}"
}

function render_json(    o, i, a, k, ed, reason, first, sep, m, items) {
    reason = msg; first = ""
    if (e && cut[e] != "" && (k = index(msg, cut[e])) > 0) { reason = substr(msg, 1, k - 1); first = substr(msg, k + length(cut[e])) }
    if (reason !~ /\.$/) reason = reason "."
    o = "{\"file\":" q(path) ",\"severity\":" q(kind) ",\"code\":" q(e ? code[e] : "") ",\"line\":" r0 ",\"column\":" c0 ",\"end_line\":" er0 ",\"end_column\":" ec0
    o = o ",\"message\":" q(msg) ",\"reason\":" q((e ? lead[e] : "") reason) ",\"because\":" q(likely != "" ? substr(likely, 2) : e ? because[e] : "")
    o = o ",\"notes\":["
    for (i = 1; i <= nn; i++) {
        s_ = line_of(path, nr[i])
        o = o (i > 1 ? "," : "") "{\"line\":" nr[i] ",\"column\":" nc[i] ",\"end_line\":" (ner[i] ? ner[i] : nr[i]) ",\"end_column\":" (ner[i] ? nec[i] : nc[i] + token_len(s_, nc[i]) - 1) ",\"message\":" q(nt[i]) "}"
    }
    o = o "],\"do\":["
    sep = ""
    if (first != "") { o = o q(upper(first)); sep = "," }
    m = split(substr(notes, 2), items, "\n"); for (i = 1; i <= m; i++) { o = o sep q(items[i]); sep = "," }
    if (e) { m = split(substr(dos[e], 2), items, "\n"); for (i = 1; i <= m; i++) if (items[i] != "") { o = o sep q(items[i]); sep = "," } }
    o = o "]"
    if (e && conf[e] != "") o = o ",\"config\":" q(conf[e])
    if (e && ignore[e] != "") o = o ",\"ignore\":" q(ignore[e])
    if (e && fix[e] != "") {
        a = fix[e]; k = index(a, " ")
        ed = edits(k ? substr(a, 1, k - 1) : a, k ? unquote(substr(a, k + 1)) : "")
        if (ed != "") o = o ",\"fix\":{\"edits\":[" ed "]}"
    }
    o = o ",\"choices\":["
    sep = ""
    for (i = 1; i <= nch; i++) {
        ed = edits(ch_action[i], ch_arg[i])
        if (ed == "") continue
        o = o sep "{\"pick\":" i ",\"label\":" q(ch_label[i]) ",\"edits\":[" ed "]}"; sep = ","
    }
    o = o "],\"see\":["
    if (e) for (i = 1; i <= sees[e]; i++) o = o (i > 1 ? "," : "") "{\"label\":" q(see_label[e, i]) ",\"path\":" q(see_path[e, i]) "}"
    print o "]}"
}

# A note says more about the error or warning before it, at a place of its own: path:line:column, and where what it is about ends.
function read_note(l, k,    p, a, m) {
    p = substr(l, 1, k - 1)
    m = split(p, a, ":")
    if (m >= 5 && a[m - 3] ~ /^[0-9]+$/ && a[m - 2] ~ /^[0-9]+$/) {
        nr[++nn] = a[m - 3] + 0; nc[nn] = a[m - 2] + 0; ner[nn] = a[m - 1] + 0; nec[nn] = a[m] + 0
    } else {
        nr[++nn] = a[m - 1] + 0; nc[nn] = a[m] + 0; ner[nn] = 0; nec[nn] = 0
    }
    nt[nn] = substr(l, k + 8)
}

# The line of note i, with - under what it is about, and what it says after them.
function show_note(i, w,    s, from, to) {
    s = line_of(path, nr[i])
    from = nc[i]
    to = ner[i] == nr[i] && nec[i] >= from ? nec[i] : from + token_len(s, from) - 1
    print prose(sprintf("%" w "s", nr[i]) " " s)
    print under(sprintf("%" w "s", nr[i]) " ", w + 1) under(s, from - 1) paint(marks(s, from, to - from + 1, "-") " " nt[i], NOTE)
}

{
    l = $0
    if (substr(l, 1, 2) == "; ") l = substr(l, 3)
    if ((k = index(l, ": note: ")) > 0 && substr(l, 1, k - 1) ~ /:[0-9]+:[0-9]+$/) {
        if (form == "short") {
            if (!wide && l ~ /:[0-9]+:[0-9]+:[0-9]+:[0-9]+: note: /) sub(/:[0-9]+:[0-9]+: note: /, ": note: ", l)
            print colour ? short_paint(l, ": note: ", NOTE) : l
        } else if ((form == "long" || form == "json") && pending) read_note(l, k)
        else if (form != "fix") print $0
        next
    }
    if (pending) render()
    kind = ""
    if ((k = index(l, ": error: ")) > 0) { kind = "error"; msg = substr(l, k + 9) }
    else if ((k = index(l, ": warning: ")) > 0) { kind = "warning"; msg = substr(l, k + 11) }
    place = substr(l, 1, k - 1)
    if (kind == "" || place !~ /:[0-9]+:[0-9]+$/) { print $0; next }
    # frc can give where what the message is about ends, too, as path:line:column:line:column.
    er0 = ec0 = 0
    if (place ~ /:[0-9]+:[0-9]+:[0-9]+:[0-9]+$/) {
        ec0 = place; sub(/.*:/, "", ec0); ec0 = ec0 + 0; sub(/:[0-9]+$/, "", place)
        er0 = place; sub(/.*:/, "", er0); er0 = er0 + 0; sub(/:[0-9]+$/, "", place)
    }
    if (form == "short") {
        l = wide ? l : place ": " kind ": " msg
        print colour ? short_paint(l, ": " kind ": ", kind == "error" ? ERROR : WARNING) : l
        next
    }
    c0 = place; sub(/.*:/, "", c0); c0 = c0 + 0
    sub(/:[0-9]+$/, "", place)
    r0 = place; sub(/.*:/, "", r0); r0 = r0 + 0
    path = place; sub(/:[0-9]+$/, "", path)
    if (er0 < r0 || er0 == r0 && ec0 < c0) { er0 = r0; ec0 = c0 + token_len(line_of(path, r0), c0) - 1 }
    erow = er0; ecol = ec0
    e = entry(msg)
    choices(e, path, r0, c0)
    if (form == "fix") {
        if (kind != "error") next
        us = "\037"
        print path us r0 us c0 us msg us er0 us ec0
        if (e && fix[e] != "") { a = fix[e]; k = index(a, " "); print "fix" us (k ? substr(a, 1, k - 1) us unquote(substr(a, k + 1)) : a us) }
        for (i = 1; i <= nch; i++) print "choose" us ch_action[i] us ch_arg[i] us ch_label[i]
        exit
    }
    pending = 1
    nn = 0
}

END { if (pending) render() }

function render(    w, i, label, sep) {
    pending = 0
    if (form == "json") { render_json(); return }
    if (told++) print ""
    hue = kind == "error" ? ERROR : WARNING
    if (kind == "error") print strong("line " r0 " in " path) " " paint("has an error!", BOLD ";" ERROR)
    else print strong("line " r0 " in " path) " " paint("has a warning", BOLD ";" WARNING)
    print paint(rule, DIM)
    src = line_of(path, r0)
    pad = under(r0 " ", length(r0) + 1)
    # The place where what is there twice is first, as a line of its own above the error.
    if (e && first_place[e] && (fp = first_of(path, substr(src, c0, token_len(src, c0)), r0, c0)) != "") {
        split(fp, at, " ")
        fs_ = line_of(path, at[1])
        if (at[1] != r0) {
            print prose(at[1] " " fs_)
            print under(at[1] " ", length(at[1]) + 1) under(fs_, at[2] - 1) paint(marks(fs_, at[2], token_len(fs_, at[2]), "-") " first here", NOTE)
        }
    }
    w = length(er0)
    for (i = 1; i <= nn; i++) if (length(nr[i]) > w) w = length(nr[i])
    label = ""; sep = ""
    for (i = 1; i <= nn; i++) if (nr[i] == r0 && nc[i] == c0) { label = label sep nt[i]; sep = "; " }
    for (i = 1; i <= nn; i++) if (nr[i] < r0) show_note(i, w)
    show_span(path, r0, c0, er0, ec0, label, w)
    for (i = 1; i <= nn; i++) if (nr[i] > r0 || nr[i] == r0 && er0 > r0 && nc[i] != c0) show_note(i, w)
    print paint(rule, DIM)
    reason = msg; first = ""
    if (e && cut[e] != "" && (k = index(msg, cut[e])) > 0) {
        reason = substr(msg, 1, k - 1)
        first = substr(msg, k + length(cut[e]))
    }
    if (reason !~ /\.$/) reason = reason "."
    print strong("The reason is, that ") prose((e ? lead[e] : "") reason (likely != "" ? likely : e && because[e] != "" ? " " because[e] : ""))
    print paint(rule, DIM)
    print paint("What you can do:", BOLD ";" HINT)
    print ""
    if (e && fix[e] != "") {
        a = fix[e]; k = index(a, " ")
        p = preview(path, r0, c0, msg, k ? substr(a, 1, k - 1) : a, k ? unquote(substr(a, k + 1)) : "")
        if (p != "") print hint("You can try to fix it using fahr compiler fixer: " fixer " " path ", which writes:") p
    } else if (nch) {
        shown = 0
        for (i = 1; i <= nch; i++) {
            p = preview(path, r0, c0, msg, ch_action[i], ch_arg[i])
            if (p == "") continue
            if (!shown++) print hint("You can try to fix it using fahr compiler fixer: " fixer " " path " --pick N, with one of these:")
            print paint("    " i ". " ch_label[i], HINT) p
        }
    }
    if (e && conf[e] != "") {
        if (config != "") print hint("Change fahr.config: " conf[e])
        else print hint("Add a fahr.config next to the project's files: " conf[e])
    }
    if (first != "") print hint(upper(first))
    m = split(substr(notes, 2), items, "\n"); for (i = 1; i <= m; i++) print hint(items[i])
    if (e) { m = split(substr(dos[e], 2), items, "\n"); for (i = 1; i <= m; i++) if (items[i] != "") print hint(items[i]) }
    if (e && ignore[e] != "") {
        if (kind == "error") print hint("Not using --pedantic, or leaving this file out of pedantic in fahr.config")
        else print hint("Ignore it, with consideration of " ignore[e])
    }
    if (e && code[e] != "") print hint("More about it: " self " explain ") paint(code[e], BOLD ";" HINT)
    print hint("Using reference for: " (e ? see[e] : "the design (docs/design.md), and what frc checks (frc/README.md#what-it-checks)"))
}
