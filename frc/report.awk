# Writes frc's messages in the long form, or as they are in the short one. Other lines go through as they are.
#
#   awk -f token.awk -f report.awk -v form=long -v table=frc/reports.txt -v config=PATH
#
# form is long or short, or fix, which writes only the first error, as the fix action from the table, the path, the line, the column and the
# text, with tabs between them.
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
        if (l ~ /^cut /) { c = substr(l, 5); gsub(/^"|"$/, "", c); cut[n] = c }
        else if (l ~ /^because /) because[n] = substr(l, 9)
        else if (l ~ /^lead /) { c = substr(l, 6); gsub(/^"|"$/, "", c); lead[n] = c }
        else if (l ~ /^fix /) fix[n] = substr(l, 5)
        else if (l ~ /^config /) conf[n] = substr(l, 8)
        else if (l ~ /^do /) dos[n] = dos[n] "\n" substr(l, 4)
        else if (l ~ /^ignore /) ignore[n] = substr(l, 8)
        else if (l ~ /^see /) {
            s = substr(l, 5); k = index(s, " = ")
            see[n] = see[n] (see[n] == "" ? "" : ", ") substr(s, 1, k - 1) " (" substr(s, k + 3) ")"
        }
    }
    close(table)
    told = 0
}

# Which entry of the table a message has, or 0.
function entry(text,    i) {
    for (i = 1; i <= w; i++) if (index(text, whens[i])) return whenof[i]
    return 0
}

function upper(s) { return toupper(substr(s, 1, 1)) substr(s, 2) }

# The line of a file, or "" if there is none.
function line_of(path, want,    l, i) {
    if (!(path in read_)) {
        read_[path] = 1; i = 0
        while ((getline l < path) > 0) lines[path, ++i] = l
        close(path)
    }
    return ((path, want) in lines) ? lines[path, want] : ""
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

function marks(s, p, n,    i, c, out) {
    out = ""
    for (i = p; i < p + n; i++) {
        c = substr(s, i, 1)
        if (c == "" || c < "\200" || c > "\277") out = out "^"
    }
    return out
}

{
    l = $0
    if (substr(l, 1, 2) == "; ") l = substr(l, 3)
    kind = ""
    if ((k = index(l, ": error: ")) > 0) { kind = "error"; text = substr(l, k + 9) }
    else if ((k = index(l, ": warning: ")) > 0) { kind = "warning"; text = substr(l, k + 11) }
    place = substr(l, 1, k - 1)
    if (kind == "" || place !~ /:[0-9]+:[0-9]+$/) { print $0; next }
    if (form == "short") { print l; next }
    col = place; sub(/.*:/, "", col)
    sub(/:[0-9]+$/, "", place)
    row = place; sub(/.*:/, "", row)
    path = place; sub(/:[0-9]+$/, "", path)
    e = entry(text)
    if (form == "fix") {
        if (kind == "error") { print (e ? fix[e] : "") "\t" path "\t" row "\t" col "\t" text; exit }
        next
    }

    if (told++) print ""
    if (kind == "error") print "line " row " in " path " has an error!"
    else print "line " row " in " path " has a warning"
    print rule
    src = line_of(path, row + 0)
    print row " " src
    print under(row " ", length(row) + 1) under(src, col - 1) marks(src, col, token_len(src, col + 0))
    print rule
    reason = text; first = ""
    if (e && cut[e] != "" && (k = index(text, cut[e])) > 0) {
        reason = substr(text, 1, k - 1)
        first = substr(text, k + length(cut[e]))
    }
    if (reason !~ /\.$/) reason = reason "."
    print "The reason is, that " (e ? lead[e] : "") reason (e && because[e] != "" ? " " because[e] : "")
    print rule
    print "What you can do:"
    print ""
    if (e && fix[e] != "") print "* You can try to fix it using fahr compiler fixer: frc fix " path
    if (e && conf[e] != "") {
        if (config != "") print "* Change fahr.config: " conf[e]
        else print "* Add a fahr.config next to the project's files: " conf[e]
    }
    if (first != "") print "* " upper(first)
    if (e) { m = split(substr(dos[e], 2), items, "\n"); for (i = 1; i <= m; i++) if (items[i] != "") print "* " items[i] }
    if (e && ignore[e] != "") {
        if (kind == "error") print "* Not using --pedantic, or leaving this file out of pedantic in fahr.config"
        else print "* Ignore it, with consideration of " ignore[e]
    }
    print "* Using reference for: " (e ? see[e] : "the design (docs/design.md), and what frc checks (frc/README.md#what-it-checks)")
}
