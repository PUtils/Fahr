# frc fix's changes. Reads a file, and writes it with one change for one error, or exits with 1 if this action cannot make it here.
#
#   awk -f token.awk -f fix.awk -v action=ACTION -v row=LINE -v col=COLUMN -v text=MESSAGE FILE
#
# An action is named in reports.txt, after fix, for the messages it fixes. To add one: write a function fix_ACTION that changes lines[], and returns
# 1 if it could, add it to the list in END, and name it in reports.txt. frc fix checks the file again after the change, and keeps it only if frc no
# longer gives the same error at the same place, so an action has to be sure only of where it writes, not of what frc then says.
{ lines[NR] = $0 }

# The end of the code on line i: where a // comment starts, or the end, without the spaces before it. Text in quotes is skipped.
function code_end(i,    s, p, c, q) {
    s = lines[i]
    for (p = 1; p <= length(s); p++) {
        c = substr(s, p, 1)
        if (c == "\"" || c == "'") { p = p + token_len(s, p) - 1; continue }
        if (substr(s, p, 2) == "//") break
    }
    q = p - 1
    while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
    return q
}

# Writes t right after the last code before the error: on its line, or on the lines above.
function after_code(t,    i, q) {
    q = col - 1
    while (q > 0 && substr(lines[row], q, 1) ~ /[ \t]/) q--
    i = row
    while (q == 0 && i > 1) { i--; q = code_end(i) }
    if (q == 0) return 0
    lines[i] = substr(lines[i], 1, q) t substr(lines[i], q + 1)
    return 1
}

# expected ; here: a ; ) ] or } that is missing. A } at the end of the file goes on a line of its own.
function fix_insert_expected(    t) {
    t = substr(text, 10, 1)
    if (t !~ /[;)\]}]/) return 0
    if (t == "}" && index(text, "the end of the file")) { lines[++count] = "}"; return 1 }
    return after_code(t)
}

# A word that is there twice: the second goes, with the spaces after it.
function fix_drop_word(    s, n) {
    s = lines[row]
    n = token_len(s, col)
    while (substr(s, col + n, 1) ~ /[ \t]/) n++
    lines[row] = substr(s, 1, col - 1) substr(s, col + n)
    return 1
}

# A file listed twice in fahr.config: the second goes, with its ;.
function fix_drop_listed(    s, n) {
    s = lines[row]
    if (substr(s, col, 1) != "\"") return 0
    n = token_len(s, col)
    while (substr(s, col + n, 1) ~ /[ \t]/) n++
    if (substr(s, col + n, 1) != ";") return 0
    n++
    while (substr(s, col + n, 1) ~ /[ \t]/) n++
    lines[row] = substr(s, 1, col - 1) substr(s, col + n)
    return 1
}

# recursive in front of a function, where fahr.config asks for it.
function fix_recursive() {
    lines[row] = substr(lines[row], 1, col - 1) "recursive " substr(lines[row], col)
    return 1
}

# A value of one name or number that goes to another integer type: as and that type, without its mode or range.
function fix_cast(    s, n, k, t, m, words, i) {
    k = index(text, ", and goes to ")
    if (!k) return 0
    t = substr(text, k + 14)
    sub(/\. Cast it with as$/, "", t)
    m = split(t, words, " ")
    t = ""
    for (i = 1; i <= m; i++) if (words[i] ~ /^[iu](8|16|32|64)$/) { t = words[i]; break }
    if (t == "") return 0
    s = lines[row]
    if (substr(s, col, 1) !~ /[A-Za-z_0-9]/) return 0
    n = token_len(s, col)
    k = col + n
    while (substr(s, k, 1) ~ /[ \t]/) k++
    if (substr(s, k, 1) !~ /[;),\]]/) return 0
    lines[row] = substr(s, 1, col + n - 1) " as " t substr(s, col + n)
    return 1
}

END {
    row = row + 0; col = col + 0; count = NR
    if (row < 1 || row > NR + 1) exit 1
    if (action == "insert-expected") ok = fix_insert_expected()
    else if (action == "drop-word") ok = fix_drop_word()
    else if (action == "drop-listed") ok = fix_drop_listed()
    else if (action == "recursive") ok = fix_recursive()
    else if (action == "cast") ok = fix_cast()
    if (!ok) exit 1
    for (i = 1; i <= count; i++) print lines[i]
}
