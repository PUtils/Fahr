# Writes frc's messages in the long form, or as they are in the short one. Other lines go through as they are.
#
#   awk -f token.awk -f fixes.awk -f report.awk -v form=long -v table=frc/reports.txt -v grammar=docs/grammar.md -v config=PATH -v fixer="frc fix"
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
        if (l ~ /^cut /) cut[n] = unquote(substr(l, 5))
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
        }
    }
    close(table)
    if (grammar != "") load_keywords(grammar)
    if (fixer == "") fixer = "frc fix"
    told = 0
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
function show_span(path, r, c, er, ec,    i, s, from, to, w) {
    w = length(er)
    for (i = r; i <= er; i++) {
        if (er - r > 3 && i == r + 2) { print under("", w) " ..."; i = er - 1; continue }
        s = line_of(path, i)
        from = i == r ? c : 1
        if (i > r) while (substr(s, from, 1) ~ /[ \t]/) from++
        to = i == er ? ec : length(s)
        if (i < er) while (to > from && substr(s, to, 1) ~ /[ \t]/) to--
        if (to < from) to = from
        print sprintf("%" w "s", i) " " s
        print under(sprintf("%" w "s", i) " ", w + 1) under(s, from - 1) marks(s, from, to - from + 1, "^")
    }
}

# What a change would write: its lines, each as "number | line", one under another, or "" if it cannot be made.
function preview(path, r, c, t, action, arg,    m, i, out) {
    delete lines
    m = load(path)
    for (i = 1; i <= m; i++) lines[i] = src_[path, i]
    count = m; row = r; col = c; text = t
    if (!apply(action, arg)) return ""
    out = ""
    for (i = 1; i <= count; i++)
        if (i > m || lines[i] != src_[path, i]) out = out "\n" "      " i " | " lines[i]
    return out
}

{
    l = $0
    if (substr(l, 1, 2) == "; ") l = substr(l, 3)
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
    if (form == "short") { print (wide ? l : place ": " kind ": " msg); next }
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

    if (told++) print ""
    if (kind == "error") print "line " r0 " in " path " has an error!"
    else print "line " r0 " in " path " has a warning"
    print rule
    src = line_of(path, r0)
    pad = under(r0 " ", length(r0) + 1)
    # The place where what is there twice is first, as a line of its own above the error.
    if (e && first_place[e] && (fp = first_of(path, substr(src, c0, token_len(src, c0)), r0, c0)) != "") {
        split(fp, at, " ")
        fs_ = line_of(path, at[1])
        if (at[1] != r0) {
            print at[1] " " fs_
            print under(at[1] " ", length(at[1]) + 1) under(fs_, at[2] - 1) marks(fs_, at[2], token_len(fs_, at[2]), "-") " first here"
        }
    }
    show_span(path, r0, c0, er0, ec0)
    print rule
    reason = msg; first = ""
    if (e && cut[e] != "" && (k = index(msg, cut[e])) > 0) {
        reason = substr(msg, 1, k - 1)
        first = substr(msg, k + length(cut[e]))
    }
    if (reason !~ /\.$/) reason = reason "."
    print "The reason is, that " (e ? lead[e] : "") reason (likely != "" ? likely : e && because[e] != "" ? " " because[e] : "")
    print rule
    print "What you can do:"
    print ""
    if (e && fix[e] != "") {
        a = fix[e]; k = index(a, " ")
        p = preview(path, r0, c0, msg, k ? substr(a, 1, k - 1) : a, k ? unquote(substr(a, k + 1)) : "")
        if (p != "") print "* You can try to fix it using fahr compiler fixer: " fixer " " path ", which writes:" p
    } else if (nch) {
        shown = 0
        for (i = 1; i <= nch; i++) {
            p = preview(path, r0, c0, msg, ch_action[i], ch_arg[i])
            if (p == "") continue
            if (!shown++) print "* You can try to fix it using fahr compiler fixer: " fixer " " path " --pick N, with one of these:"
            print "    " i ". " ch_label[i] p
        }
    }
    if (e && conf[e] != "") {
        if (config != "") print "* Change fahr.config: " conf[e]
        else print "* Add a fahr.config next to the project's files: " conf[e]
    }
    if (first != "") print "* " upper(first)
    m = split(substr(notes, 2), items, "\n"); for (i = 1; i <= m; i++) print "* " items[i]
    if (e) { m = split(substr(dos[e], 2), items, "\n"); for (i = 1; i <= m; i++) if (items[i] != "") print "* " items[i] }
    if (e && ignore[e] != "") {
        if (kind == "error") print "* Not using --pedantic, or leaving this file out of pedantic in fahr.config"
        else print "* Ignore it, with consideration of " ignore[e]
    }
    print "* Using reference for: " (e ? see[e] : "the design (docs/design.md), and what frc checks (frc/README.md#what-it-checks)")
}
