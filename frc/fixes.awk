# frc fix's changes, on lines[1] to lines[count], for the error at line row, byte col, with the message text. What it is about ends at line
# erow, byte ecol, its last byte, where that is known. fix.awk runs one on a file, and
# report.awk runs one on a copy of the lines, to show what it would write.
#
# Each is named in reports.txt, after fix for a change that keeps what the program means, or after choose for one of several, where only the
# programmer knows which is meant. To add one: write a function here that changes lines[] and returns 1 if it could, and add it to apply.
# frc fix checks the file again after a change, and keeps it only if frc no longer gives the same error at the same place, so a change has to be
# sure only of where it writes, not of what frc then says.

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

# The token at the error, and the spaces after it, are replaced with t.
function replace_token(t, spaces,    s, n) {
    s = lines[row]
    n = token_len(s, col)
    if (spaces) while (substr(s, col + n, 1) ~ /[ \t]/) n++
    lines[row] = substr(s, 1, col - 1) t substr(s, col + n)
    return 1
}

# expected ; here: a ; ) ] or } that is missing. A } at the end of the file goes on a line of its own.
function fix_insert_expected(    t) {
    t = substr(text, 10, 1)
    if (t !~ /[;)\]}]/) return 0
    if (t == "}" && index(text, "the end of the file")) {
        if (count > 0 && lines[count] ~ /^[ \t]*$/) lines[count] = "}"; else lines[++count] = "}"
        return 1
    }
    return after_code(t)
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

# A value that goes to another integer type: as and that type, without its mode or range. A value of more than one token, on one line, goes in
# parentheses first.
function fix_cast(    s, n, k, t, m, words, i) {
    k = index(text, ", and goes to ")
    if (!k) return 0
    t = substr(text, k + 14)
    sub(/\. Cast it with as$/, "", t)
    m = split(t, words, " ")
    t = ""
    for (i = 1; i <= m; i++) if (words[i] ~ /^[iu](8|16|32|64)$/) { t = words[i]; break }
    if (t == "" || index(t, "[")) return 0
    s = lines[row]
    if (erow + 0 == row && ecol + 0 > col + token_len(s, col) - 1) {
        n = ecol + 0
        if (substr(s, col, 1) == "(" && substr(s, n, 1) == ")" && balanced(substr(s, col + 1, n - col - 1)))
            lines[row] = substr(s, 1, n) " as " t substr(s, n + 1)
        else
            lines[row] = substr(s, 1, col - 1) "(" substr(s, col, n - col + 1) ") as " t substr(s, n + 1)
        return 1
    }
    if (substr(s, col, 1) !~ /[A-Za-z_0-9]/) return 0
    n = token_len(s, col)
    k = col + n
    while (substr(s, k, 1) ~ /[ \t]/) k++
    if (substr(s, k, 1) !~ /[;),\]]/) return 0
    lines[row] = substr(s, 1, col + n - 1) " as " t substr(s, col + n)
    return 1
}

# Whether the parentheses in s close what they open, in order.
function balanced(s,    i, d, c) {
    d = 0
    for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "(") d++
        if (c == ")" && --d < 0) return 0
    }
    return d == 0
}

# A statement after if, while or for that is not in braces: from the error to its ; on the same line.
function fix_braces(    s, p, c) {
    s = lines[row]
    for (p = col; p <= length(s); p++) {
        c = substr(s, p, 1)
        if (c == "\"" || c == "'") { p = p + token_len(s, p) - 1; continue }
        if (c == "{" || c == "}") return 0
        if (c == ";") break
    }
    if (p > length(s)) return 0
    lines[row] = substr(s, 1, col - 1) "{ " substr(s, col, p - col + 1) " }" substr(s, p + 1)
    return 1
}

# a < b < c, at the second sign: a < b and b < c, where b is one name or number.
function fix_chain(    s, b, q, p, at) {
    s = lines[row]
    at = col
    # The error can be at the second sign, or at what comes after it.
    if (substr(s, at, token_len(s, at)) !~ /^(<|>|<=|>=|==|!=)$/) {
        q = at - 1
        while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
        if (q > 1 && substr(s, q - 1, 2) ~ /^(<=|>=|==|!=)$/) q--
        if (substr(s, q, token_len(s, q)) !~ /^(<|>|<=|>=|==|!=)$/) return 0
        at = q
    }
    q = at - 1
    while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
    p = q
    while (p > 1 && substr(s, p - 1, 1) ~ /[A-Za-z_0-9]/) p--
    b = substr(s, p, q - p + 1)
    if (b !~ /^[A-Za-z_0-9]+$/) return 0
    lines[row] = substr(s, 1, q) " and " b substr(s, q + 1)
    return 1
}

# ret with a value in a void function: the value goes, up to the ; on the same line.
function fix_drop_value(    s, p, q) {
    s = lines[row]
    p = index(substr(s, col), ";")
    if (!p) return 0
    q = col - 1
    while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
    lines[row] = substr(s, 1, q) substr(s, col + p - 1)
    return 1
}

# The word before the error, past spaces, is replaced with t.
function fix_rename_before(t,    s, p) {
    s = lines[row]
    p = word_before(s, col)
    if (!p) return 0
    lines[row] = substr(s, 1, p - 1) t substr(s, p + token_len(s, p))
    return 1
}

# "old new": the last old, as a whole word, before the end of the token at the error, on its line or the two above, becomes new.
function fix_respell(arg,    old, new, k, i, s, p, from, q, last, end) {
    k = index(arg, " ")
    old = substr(arg, 1, k - 1); new = substr(arg, k + 1)
    for (i = row; i >= 1 && i >= row - 2; i--) {
        s = lines[i]
        end = i == row ? col + token_len(s, col) - 1 : length(s)
        last = 0; from = 1
        while ((p = index(substr(s, from), old)) > 0) {
            q = from + p - 1
            if (q + length(old) - 1 > end) break
            if ((q == 1 || substr(s, q - 1, 1) !~ /[A-Za-z_0-9]/) && substr(s, q + length(old), 1) !~ /[A-Za-z_0-9]/) last = q
            from = q + 1
        }
        if (last) { lines[i] = substr(s, 1, last - 1) new substr(s, last + length(old)); return 1 }
    }
    return 0
}

# What the error is about, as written: from col to ecol where that is on the same line, or the token at col.
function span_text(    s) {
    s = lines[row]
    if (erow + 0 == row && ecol + 0 >= col) return substr(s, col, ecol - col + 1)
    return substr(s, col, token_len(s, col))
}

# What the error is about goes, with the spaces before it: for what does nothing, such as an else after a value that is never Undefined.
function fix_drop_span(    s, a) {
    if (erow + 0 != row || ecol + 0 < col) return 0
    s = lines[row]
    a = col
    while (a > 1 && substr(s, a - 1, 1) ~ /[ \t]/) a--
    lines[row] = substr(s, 1, a - 1) substr(s, ecol + 1)
    return 1
}

# A line before the statement that leaves the function where cond holds, with ret, so that what is after it knows that cond does not. cond
# has {} for what the error is about.
function fix_guard(cond,    s, ind, e, i, k, out, r, lo, hi, v, n) {
    e = span_text()
    if (index(cond, "{range}")) {
        r = asked_range()
        if (r == "") return 0
        # A name with a number added or taken away: the range is moved, so that the test is about the name, which is what frc learns from.
        if (match(r, /^-?[0-9]+\.\.-?[0-9]+$/) && match(e, /^[A-Za-z_][A-Za-z_0-9]* *[-+] *[0-9]+$/)) {
            v = e; sub(/ *[-+].*/, "", v)
            n = e; sub(/^[^-+]*/, "", n); gsub(/ /, "", n); n = n + 0
            lo = r; sub(/\.\..*/, "", lo); hi = r; sub(/.*\.\./, "", hi)
            r = (lo - n) ".." (hi - n)
            e = v
        }
        sub(/\{range\}/, r, cond)
    }
    if (e !~ /^[A-Za-z_0-9.]+$/ && e !~ /^\(.*\)$/) e = "(" e ")"
    out = ""
    while ((k = index(cond, "{}")) > 0) { out = out substr(cond, 1, k - 1) e; cond = substr(cond, k + 2) }
    out = out cond
    s = lines[row]
    match(s, /^[ \t]*/)
    ind = substr(s, 1, RLENGTH)
    for (i = count; i >= row; i--) lines[i + 1] = lines[i]
    count++
    lines[row] = ind "if (" out ") { ret; }"
    return 1
}

# The range that the message asks for, as in like if (x in 0..10): in 0..10.
function asked_range(    k, t) {
    k = index(text, "like if (")
    if (!k) return ""
    t = substr(text, k + 9)
    sub(/\)$/, "", t)
    sub(/^[^ ]+ in /, "", t)
    return t
}

# Two values that do not go together, as in a < b: the one at side 1 or 2 is cast to the other's type. Both are one name or number.
function fix_cast_side(side,    s, k, t, types, n, p, q, op, r, b, c) {
    k = index(text, "do not go together: ")
    if (!k) return 0
    t = substr(text, k + 20)
    sub(/\. Cast one with as$/, "", t)
    n = split(t, types, " and ")
    if (n != 2) return 0
    for (k = 1; k <= 2; k++) { sub(/.* /, "", types[k]); if (types[k] !~ /^[iu](4|8|16|32|64)$/) return 0 }
    s = lines[row]
    # The place can be the first of the two, or the second, after the operator: then the first is found before it.
    c = col
    if (erow == row && ecol > col) c = col
    else {
        q = col - 1
        while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
        if (q > 0 && substr(s, q, 1) ~ /[-<>=!+*\/%]/) {
            while (q > 1 && substr(s, q - 1, 1) ~ /[<>=!]/) q--
            q--
            while (q > 0 && substr(s, q, 1) ~ /[ \t]/) q--
            while (q > 1 && substr(s, q - 1, 1) ~ /[A-Za-z_0-9]/) q--
            c = q
        }
    }
    if (substr(s, c, 1) !~ /[A-Za-z_0-9]/) return 0
    p = c + token_len(s, c)
    q = p
    while (substr(s, q, 1) ~ /[ \t]/) q++
    op = substr(s, q, token_len(s, q))
    if (op !~ /^(<|>|<=|>=|==|!=|\+|-|\*|\/|%)$/) return 0
    r = q + length(op)
    while (substr(s, r, 1) ~ /[ \t]/) r++
    if (substr(s, r, 1) !~ /[A-Za-z_0-9]/) return 0
    b = r + token_len(s, r)
    if (side == 1) lines[row] = substr(s, 1, p - 1) " as " types[2] substr(s, p)
    else lines[row] = substr(s, 1, b - 1) " as " types[1] substr(s, b)
    return 1
}

# A parameter lent to read, that is written: it is lent to edit. The parameter is the nearest read before the error, with the name at it.
function fix_lend_edit(    name, i, s, k) {
    name = substr(lines[row], col, token_len(lines[row], col))
    if (!is_word(name)) return 0
    for (i = row; i >= 1; i--) {
        s = lines[i]
        if (match(s, "read [^,()]*[^A-Za-z_0-9]" name "[,) ]")) {
            k = RSTART
            lines[i] = substr(s, 1, k - 1) "edit" substr(s, k + 4)
            return 1
        }
    }
    return 0
}

# A variable that is read before it has a value on every way: it gets a first value where it is declared, false for a bool and 0 otherwise.
function fix_init(    name, i, s, k, v) {
    k = index(text, "on every way to here: ")
    if (!k) return 0
    name = substr(text, k + 22)
    for (i = row; i >= 1; i--) {
        s = lines[i]
        if (match(s, "[]A-Za-z_0-9] " name "[ \t]*;")) {
            v = substr(s, 1, RSTART) ~ /bool$/ ? "false" : "0"
            k = RSTART + RLENGTH - 1
            while (k > 1 && substr(s, k - 1, 1) ~ /[ \t]/) k--
            lines[i] = substr(s, 1, k - 1) " = " v substr(s, k)
            return 1
        }
    }
    return 0
}

# Text in single quotes that is more than one character: in double quotes.
function fix_requote(    s, n) {
    s = lines[row]
    if (substr(s, col, 1) != "'") return 0
    n = token_len(s, col)
    if (substr(s, col + n - 1, 1) != "'" || n < 3) return 0
    lines[row] = substr(s, 1, col - 1) "\"" substr(s, col + 1, n - 2) "\"" substr(s, col + n)
    return 1
}

# Text that is not closed on its line: it is closed before the ; that ends the line, or at the end of the line.
function fix_close_text(    s, k) {
    s = lines[row]
    k = length(s)
    while (k > col && substr(s, k, 1) ~ /[ \t]/) k--
    if (substr(s, k, 1) == ";") lines[row] = substr(s, 1, k - 1) "\"" substr(s, k)
    else lines[row] = s "\""
    return 1
}

# Makes the change named action, with arg. Returns 1 if it could.
function apply(action, arg,    n, r) {
    row = row + 0; col = col + 0
    if (row < 1 || row > count + 1) return 0
    if (action == "insert-expected") return fix_insert_expected()
    if (row == count + 1) lines[++count] = ""
    if (action == "drop-word") return replace_token("", 1)
    if (action == "drop-listed") return fix_drop_listed()
    if (action == "recursive") { lines[row] = substr(lines[row], 1, col - 1) "recursive " substr(lines[row], col); return 1 }
    if (action == "cast") return fix_cast()
    if (action == "braces") return fix_braces()
    if (action == "chain") return fix_chain()
    if (action == "drop-value") return fix_drop_value()
    if (action == "insert") { lines[row] = substr(lines[row], 1, col - 1) arg substr(lines[row], col); return 1 }
    if (action == "insert-after") { n = token_len(lines[row], col); lines[row] = substr(lines[row], 1, col + n - 1) arg substr(lines[row], col + n); return 1 }
    if (action == "rename") return is_word(substr(lines[row], col, token_len(lines[row], col))) && replace_token(arg, 0)
    if (action == "rename-before") return fix_rename_before(arg)
    if (action == "respell") return fix_respell(arg)
    if (action == "drop-span") return fix_drop_span()
    if (action == "guard") return fix_guard(arg)
    if (action == "cast-side") return fix_cast_side(arg + 0)
    if (action == "lend-edit") return fix_lend_edit()
    if (action == "init") return fix_init()
    if (action == "requote") return fix_requote()
    if (action == "close-text") return fix_close_text()
    return 0
}
