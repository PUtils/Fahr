# frc explain: what reports.txt says about a message, found by its code, as F0042, or by a part of the message.
#
#   awk -f explain.awk -v want=F0042 reports.txt
#
# It prints the entry: the messages it is for, why Fahr has the rule, a program it is said about, what can be done, what frc fix does, and
# the pages to read. It exits with 1 if no entry is found.
# A program of the table, with \n for a new line and \\ for a \, as lines with four spaces in front.
function indent(s,    out, i, ch) {
    out = "    "
    for (i = 1; i <= length(s); i++) {
        ch = substr(s, i, 1)
        if (ch == "\\" && i < length(s)) { ch = substr(s, ++i, 1); out = out (ch == "n" ? "\n    " : ch) }
        else out = out ch
    }
    return out
}
function unquote(s) { gsub(/^"|"$/, "", s); return s }
function flush() {
    if (!n) return
    hit = toupper(want) == code || want != "" && toupper(want) !~ /^F[0-9]+$/ && (index(whens, "\n" want) || matched(want))
    if (hit) { show(); found = 1 }
    n = 0; whens = ""; code = ""; because = ""; dos = ""; fix = ""; chooses = ""; conf = ""; ign = ""; sees = ""; bad = ""; badconf = ""; run = ""
}
function matched(m,    i, k, w) {
    k = split(substr(whens, 2), w, "\n")
    for (i = 1; i <= k; i++) if (index(m, w[i]) || index(w[i], m)) return 1
    return 0
}
function show(    i, k, w, items) {
    if (found) print ""
    k = split(substr(whens, 2), w, "\n")
    print code ": " w[1]
    print "-------------------"
    if (k > 1) { printf "It is for the messages with:"; for (i = 1; i <= k; i++) printf "%s %s", (i > 1 ? "," : ""), w[i]; print "" }
    if (because != "") print "Why Fahr has this rule: " because
    if (bad != "" && bad !~ /^none /) {
        print "-------------------"
        print "For example, frc " (run != "" ? run : "check") " says it about this" (badconf != "" ? ", with this fahr.config:" : ":")
        if (badconf != "") { print ""; print indent(badconf) }
        print ""
        print indent(bad)
    }
    print "-------------------"
    print "What you can do:"
    print ""
    if (fix != "") print "* frc fix makes the change for you"
    if (chooses != "") { print "* frc fix --pick N, with one of these:"; k = split(substr(chooses, 2), items, "\n"); for (i = 1; i <= k; i++) print "    " i ". " items[i] }
    k = split(substr(dos, 2), items, "\n"); for (i = 1; i <= k; i++) print "* " items[i]
    if (conf != "") print "* Change fahr.config: " conf
    if (ign != "") print "* As a warning, ignore it, with consideration of " ign
    if (sees != "") print "* Using reference for: " sees
}
/^when / { if (!inwhen) flush(); inwhen = 1; n = 1; whens = whens "\n" substr($0, 6); next }
{ inwhen = 0 }
/^code / { code = substr($0, 6) }
/^because / { because = substr($0, 9) }
/^do / { dos = dos "\n" substr($0, 4) }
/^fix / { fix = substr($0, 5) }
/^choose / { s = substr($0, 8); k = index(s, " = "); chooses = chooses "\n" (k ? substr(s, k + 3) : s) }
/^config / { conf = substr($0, 8) }
/^ignore / { ign = substr($0, 8) }
/^bad / { bad = substr($0, 5) }
/^badconfig / { badconf = substr($0, 11) }
/^badrun / { run = substr($0, 8) }
/^see / { s = substr($0, 5); k = index(s, " = "); sees = sees (sees == "" ? "" : ", ") substr(s, 1, k - 1) " (" substr(s, k + 3) ")" }
END { flush(); if (!found) exit 1 }
