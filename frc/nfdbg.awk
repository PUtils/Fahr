# nfdbg.awk — turn frc's annotated assembly (frc build -g) into a .nfdbg sidecar.
#
# frc writes `#@nfdbg ...` comment lines into the assembly, each just before the instruction it is about. This script
# walks the assembly counting instructions (one per instruction line in the .code section, exactly as nfas counts them),
# so it can fill in the instruction indices the format wants: the line table, each function's range, and each variable's
# scope. See debug/nfdbg-format.md in the nanoFahr repository. Pass -v producer="frc X.Y" and, if known,
# -v filehash="sha256:...". The sidecar is written to standard output.

BEGIN {
    sec = "code"        # a file starts in .code (frc emits .data first, but no instruction precedes it)
    count = 0           # instructions emitted so far: the index of the next one
    nline = 0; nfun = 0; nvar = 0
    prev = ""           # the last line-table span, to run-length encode
    file_rec = ""; frame_rec = ""
    in_fun = 0; fvars = 0
}

# Our markers. Handle them before any comment stripping, and never count them as instructions.
/^[ \t]*#@nfdbg / {
    m = $0
    sub(/^[ \t]*#@nfdbg /, "", m)
    n = split(m, a, /[ \t]+/)
    kind = a[1]
    if (kind == "file")  { file_rec = m; next }
    if (kind == "frame") { frame_rec = m; next }
    if (kind == "line") {
        span = a[2] " " a[3] " " a[4] " " a[5]
        if (span != prev) {
            li_instr[nline] = count
            li_span[nline] = span
            nline++
            prev = span
        }
        next
    }
    if (kind == "fun") {
        fun_lo = count
        fun_declline = a[2]              # a[3] is the column, unused in the record
        name = m
        sub(/^fun[ \t]+[0-9]+[ \t]+[0-9]+[ \t]+/, "", name)
        fun_name = name
        in_fun = 1; fvars = 0
        next
    }
    if (kind == "var") {
        fvar[fvars] = m                  # e.g. "var reg 2 i64 n" or "var mem 14 16 8 i64 s"
        fvars++
        next
    }
    if (kind == "endfun") {
        fun_hi[nfun] = count
        fun_entry[nfun] = fun_lo
        fun_dl[nfun] = fun_declline
        fun_nm[nfun] = fun_name
        nfun++
        for (k = 0; k < fvars; k++) {
            var_lo[nvar] = fun_lo
            var_hi[nvar] = count
            var_rest[nvar] = fvar[k]
            nvar++
        }
        in_fun = 0; fvars = 0
        next
    }
    next
}

# Everything else: strip a trailing comment, trim, and decide whether it is an instruction. The .code section has no
# strings, so a plain comment strip is safe there; .data is not counted, so a mis-strip there does not matter.
{
    s = $0
    sub(/[;#].*$/, "", s)
    gsub(/^[ \t]+/, "", s); gsub(/[ \t]+$/, "", s)
    if (s == "") next
    if (s == ".code") { sec = "code"; next }
    if (s == ".data") { sec = "data"; next }
    if (s ~ /^\./) next                  # any other directive (.mem, .io, .quad, .ascii, .zero, ...)
    if (sec != "code") next
    if (s ~ /^[A-Za-z_.][A-Za-z0-9_.]*:/) {
        sub(/^[A-Za-z_.][A-Za-z0-9_.]*:[ \t]*/, "", s)
        if (s == "") next                # a label on its own line
    }
    count++                              # one instruction, eight bytes
}

END {
    print "nfdbg 1"
    if (producer != "") print "producer " producer
    print "target code_len " count
    if (file_rec != "") print file_rec
    if (filehash != "") print "filehash 0 " filehash
    if (frame_rec != "") print frame_rec
    for (i = 0; i < nfun; i++)
        print "fun " fun_entry[i] " " fun_entry[i] " " fun_hi[i] " 0 " fun_dl[i] " " fun_nm[i]
    for (i = 0; i < nvar; i++) {
        r = var_rest[i]
        sub(/^var[ \t]+/, "", r)         # "reg 2 i64 n" or "mem 14 16 8 i64 s"
        print "var " var_lo[i] " " var_hi[i] " " r
    }
    for (i = 0; i < nline; i++)
        print "line " li_instr[i] " 0 " li_span[i]
}
