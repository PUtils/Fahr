# Blanks out the statement that an error is in, so that frc can be asked about the rest of the file. Each byte of it becomes a space, and each
# newline stays, so every place after it is where it was.
#
#   awk -f token.awk -f mask.awk -v row=LINE -v col=COLUMN -v erow=LINE -v ecol=COLUMN -v words=FILE SOURCE
#
# The error is about what is from line row, byte col, to line erow, byte ecol, or about the token at row and col where erow is 0, and then
# the statement is looked for from the start of the line's code. The statement
# goes back to the ; { or } before it, and on to the ; after it, or the } of a block that it opens. What is in parentheses or brackets around
# the error is part of it, so an error inside if (...) takes the whole if, with its block, and one in a function's header the whole function.
# Text in quotes and comments do not count. The names in what is blanked out are written to words, one on a line.
{ lines[NR] = $0 }

END {
    S = ""
    for (i = 1; i <= NR; i++) { at[i] = length(S) + 1; S = S lines[i] (i < NR ? "\n" : "") }
    n = length(S)
    if (row < 1 || row > NR) { print_all(); exit 1 }
    start = at[row] + col - 1
    if (erow + 0 >= row) stop = at[erow] + ecol - 1
    else stop = start + token_len(lines[row], col) - 1
    # Where only the token is known, as for an error in how the file is written, what is wrong can be before it on its line: the statement is
    # looked for from where the line's code starts.
    if (erow + 0 < row) { k = match(lines[row], /[^ \t]/); if (k && k < col) start = at[row] + k - 1 }
    if (start > n) start = n
    if (stop > n) stop = n
    if (stop < start) stop = start

    # What is in text or a comment
    for (i = 1; i <= n; i++) {
        c = substr(S, i, 1)
        if (c == "\"" || c == "'" || c == "`") {
            for (j = i + 1; j <= n; j++) { d = substr(S, j, 1); if (d == "\\") { j++; continue } if (d == c || d == "\n") break }
            for (k = i; k <= j && k <= n; k++) quiet[k] = 1
            i = j
        } else if (substr(S, i, 2) == "//") {
            while (i <= n && substr(S, i, 1) != "\n") quiet[i++] = 1
        } else if (substr(S, i, 2) == "/*") {
            j = index(substr(S, i + 2), "*/"); j = j ? i + j + 2 : n
            for (k = i; k <= j; k++) if (substr(S, k, 1) != "\n") quiet[k] = 1
            i = j
        }
    }

    # Back to the ; { or } before the statement. Parentheses and brackets that are open where the error is are counted, so that the way on
    # goes past their closing ones.
    depth = 0; open = 0; b = 1
    for (i = start - 1; i >= 1; i--) {
        if (quiet[i]) continue
        c = substr(S, i, 1)
        if (c == ")" || c == "]") depth++
        else if (c == "(" || c == "[") { if (depth > 0) depth--; else open++ }
        else if (depth == 0 && (c == ";" || c == "{" || c == "}")) { b = i + 1; break }
    }
    # On to the ; after it, or the } that closes a block it opens.
    depth = open; brace = 0; e = n
    for (i = start; i <= n; i++) {
        if (quiet[i]) continue
        c = substr(S, i, 1)
        if (c == "(" || c == "[") depth++
        else if (c == ")" || c == "]") { if (depth > 0) depth--; else if (i > stop) { e = i - 1; break } }
        else if (c == "{") brace++
        else if (c == "}") {
            if (brace > 0) { if (--brace == 0 && depth == 0 && i >= stop) { e = i; break } }
            else if (i > stop) { e = i - 1; break }
        }
        else if (c == ";" && depth == 0 && brace == 0 && i >= stop) { e = i; break }
    }

    # A ; right after a block that ends it goes with it, as in a = f() else { ret; };
    if (substr(S, e, 1) == "}") { for (j = e + 1; j <= n && substr(S, j, 1) ~ /[ \t\n]/; j++); if (substr(S, j, 1) == ";") e = j }

    # The names in it, and then the file with it blanked out
    w = ""
    for (i = b; i <= e; i++) {
        c = substr(S, i, 1)
        if (!quiet[i] && c ~ /[A-Za-z_]/ && (i == 1 || substr(S, i - 1, 1) !~ /[A-Za-z_0-9]/)) {
            for (j = i; j <= e && substr(S, j, 1) ~ /[A-Za-z_0-9]/; j++);
            if (words != "") print substr(S, i, j - i) > words
            i = j - 1
        }
    }
    blank = 0
    for (i = b; i <= e; i++) if (substr(S, i, 1) !~ /[ \t\n]/) blank = 1
    out = substr(S, 1, b - 1)
    for (i = b; i <= e; i++) { c = substr(S, i, 1); out = out (c == "\n" ? "\n" : " ") }
    out = out substr(S, e + 1)
    printf "%s\n", out
    exit blank ? 0 : 1
}

function print_all(    i) { for (i = 1; i <= NR; i++) print lines[i] }
