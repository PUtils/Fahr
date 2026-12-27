# frc bind: from the functions to bind, as frc doc --json writes them one a line, writes one of
#
#   what=fahr    the bind form's Fahr: the host call, the buffers, a function a export that decodes and checks its arguments, calls it
#                and answers, and a main that asks which export to run
#   what=h       the C header
#   what=c       the C source; bytecode= is a file of "code", "data" and "meta" lines that bind.sh read out of the .nfb
#   what=json    the manifest, one JSON object a line
#
# with module= the module's name, prefix= the C names' prefix and source= the file's name. A function with a type that cannot be bound
# yet is said, on standard error, and the whole run fails. docs/design/bindings.md says what crosses and how.
#
# What crosses so far: integers of 8 to 64 bits in any mode, with or without a range; bool; f64; str, read or copied, and as a result;
# fixed arrays T[N] of the numbers, read, copied or lent to edit, and T[] of them, read or lent to edit, with no range on the element;
# and a void result.
#
# A call's input is the word the runtime puts first, how many bytes follow, then each argument; the bind form reads it with a cursor,
# and refuses an argument that does not fit what is left. A str and a T[] are made by frc itself, with fahr_bind_text and
# fahr_bind_view, which only a bind form may use. The answer is put together in a buffer of its own and given to the host as long as
# it is.

function fail(msg) { print "frc bind: " msg > "/dev/stderr"; failed = 1 }

function jfield(line, key,    re, v) {
    re = "\"" key "\":\"([^\"\\\\]|\\\\.)*\""
    if (!match(line, re)) return ""
    v = substr(line, RSTART + length(key) + 4, RLENGTH - length(key) - 5)
    gsub(/\\"/, "\"", v); gsub(/\\\\/, "\\", v)
    return v
}

function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }

# A type's text into T_kind (int, bool, f64, str, void), T_bits, T_signed, T_mode, T_lo, T_hi and T_base (the type without its range);
# 0 if it cannot be bound.
function parse_type(t,    w, n, i, rest) {
    t = trim(t)
    T_kind = ""; T_bits = 0; T_signed = 0; T_mode = ""; T_lo = ""; T_hi = ""; T_base = t
    if (t == "void") { T_kind = "void"; return 1 }
    if (t == "bool") { T_kind = "bool"; return 1 }
    if (t == "f64") { T_kind = "f64"; return 1 }
    if (t == "str") { T_kind = "str"; return 1 }
    n = split(t, w, /[ \t]+/)
    i = 1
    if (w[i] ~ /^(panic|clamp|modulo|assertive|wassertive)$/) { T_mode = w[i]; i++ }
    if (i > n || w[i] !~ /^[iu](8|16|32|64)$/) return 0
    T_signed = substr(w[i], 1, 1) == "i"
    T_bits = substr(w[i], 2) + 0
    T_kind = "int"
    T_base = (T_mode != "" ? T_mode " " : "") w[i]
    i++
    if (i <= n) {
        if (w[i] != "in" || i + 1 > n) return 0
        rest = w[i + 1]
        for (i = i + 2; i <= n; i++) rest = rest " " w[i]
        if (index(rest, "..") == 0) return 0
        T_lo = trim(substr(rest, 1, index(rest, "..") - 1))
        T_hi = trim(substr(rest, index(rest, "..") + 2))
    }
    return 1
}

# The type id into T_kind (int, bool, f64, str, void or agg), T_bits, T_signed, T_mode, T_lo, T_hi, T_base, T_text (the element's, for
# an array) and T_count (0, N for T[N], -1 for T[]); 0 if it cannot be bound, with T_why saying why when there is more to say.
function ty_fill(id, result,    k, e) {
    T_kind = ""; T_bits = 0; T_signed = 0; T_mode = ""; T_lo = ""; T_hi = ""; T_base = ""; T_count = 0; T_why = ""
    k = ty_kind(id)
    e = id
    if (k == "arr") {
        T_count = TLEN[id]
        e = TEL[id]
        k = ty_kind(e)
        if (k != "int" && k != "bool" && k != "f64") return 0
    }
    T_text = ty_fahr(e)
    if (k == "void" || k == "bool" || k == "f64" || k == "str") { T_kind = k; T_base = T_text; return 1 }
    if (k == "int") {
        T_kind = "int"; T_bits = TB[e]; T_signed = TS[e]; T_mode = TM[e]; T_base = ty_base(e)
        if (TR[e]) { T_lo = TLO[e]; T_hi = THI[e] }
        return 1
    }
    if (ty_agg(id)) {
        T_why = ty_why(id, 0)
        if (T_why != "") return 0
        T_kind = "agg"; T_base = T_text
        return 1
    }
    return 0
}

function ctype(kind, bits, signed) {
    if (kind == "bool") return "bool"
    if (kind == "f64") return "double"
    if (kind == "void") return "void"
    if (kind == "str") return "fahr_str"
    return (signed ? "int" : "uint") bits "_t"
}

function wire(kind, bits, signed) {
    if (kind == "int") return (signed ? "i" : "u") bits
    return kind
}

# The bounds a narrow integer has when no range is written
function lo_of(bits, signed) { if (!signed) return 0; return "-" (2 ^ (bits - 1)) }
function hi_of(bits, signed) { return signed ? 2 ^ (bits - 1) : 2 ^ bits }

# Whether the name n is a word of text
function names(text, n) { return (" " text " ") ~ ("[^A-Za-z0-9_]" n "[^A-Za-z0-9_]") }

{
    name = jfield($0, "name"); sig = jfield($0, "signature")
    if (name == "") next
    nx++
    X_name[nx] = name; X_sig[nx] = sig
    at = index(sig, name "(")
    if (at == 0) { fail(name ": cannot read its signature: " sig); next }
    head = substr(sig, 1, at - 1)
    plist = substr(sig, at + length(name) + 1)
    sub(/\)[^)]*$/, "", plist)
    # The words in front of the result's type
    n = split(trim(head), hw, /[ \t]+/)
    rt = ""
    for (i = 1; i <= n; i++) {
        if (hw[i] ~ /^(gc|ngc|recursive|unbound|pure)$/) continue
        if (hw[i] ~ /^(async|throws)/ || hw[i] ~ /^(wait|err)$/) { fail(name ": an async or throwing function cannot be bound yet"); next }
        rt = rt (rt == "" ? "" : " ") hw[i]
    }
    if (!(name in FN_np)) { fail(name ": frc gives no types for it"); next }
    # The result and the parameters, as frc's signature table has them
    if (!ty_fill(FN_rty[name], 1)) { fail(name ": its result, " rt ", cannot be bound yet" (T_why != "" ? ": " T_why : "")); next }
    if (T_count != 0) { fail(name ": its result, " rt ", cannot be bound yet"); next }
    X_rtype[nx] = rt; X_rkind[nx] = T_kind; X_rbits[nx] = T_bits; X_rsigned[nx] = T_signed; X_rmode[nx] = T_mode; X_rbase[nx] = T_base
    X_rty[nx] = FN_rty[name]
    X_var[nx] = T_kind == "str" || T_kind == "agg"
    if (T_kind == "agg") { ty_need(FN_rty[name]); ty_mark(FN_rty[name], "out", 0) }
    np = 0
    for (j = 1; j <= FN_np[name]; j++) {
        pass = FN_pass[name, j] == 1 ? "read" : FN_pass[name, j] == 2 ? "edit" : ""
        pn = FN_pname[name, j]
        p = (pass != "" ? pass " " : "") ty_fahr(FN_pty[name, j]) " " pn
        if (!ty_fill(FN_pty[name, j], 0) || T_kind == "void") { fail(name ": its parameter " pn ", " p ", cannot be bound yet" (T_why != "" ? ": " T_why : "")); next }
        count = T_count
        if (count != 0 && (T_lo != "" || T_kind == "str" || T_kind == "agg")) { fail(name ": its parameter " pn ", " p ", cannot be bound yet"); next }
        if (pass == "edit" && count == 0) { fail(name ": a parameter lent to edit that is not an array cannot be bound yet"); next }
        ptxt = T_text
        np++
        P_name[nx, np] = pn; P_type[nx, np] = ptxt; P_kind[nx, np] = T_kind; P_bits[nx, np] = T_bits
        P_signed[nx, np] = T_signed; P_mode[nx, np] = T_mode; P_lo[nx, np] = T_lo; P_hi[nx, np] = T_hi; P_base[nx, np] = T_base
        P_count[nx, np] = count; P_pass[nx, np] = pass; P_ty[nx, np] = FN_pty[name, j]
        if (count < 0 || T_kind == "str" || T_kind == "agg") X_var[nx] = 1
        if (T_kind == "agg") { ty_need(FN_pty[name, j]); ty_mark(FN_pty[name, j], "in", 0) }
    }
    X_np[nx] = np
    # How many bytes the arguments take, when that is known, and the answer after the status, at most
    inb = 0; outb = (X_rkind[nx] == "void") ? 0 : 8; X_edits[nx] = 0
    for (j = 1; j <= np; j++) {
        inb += P_count[nx, j] > 0 ? 8 + 8 * P_count[nx, j] : 8
        if (P_pass[nx, j] == "edit") { outb += 8 + 8 * (P_count[nx, j] > 0 ? P_count[nx, j] : MOST); X_edits[nx]++ }
    }
    X_inb[nx] = inb; X_outb[nx] = outb
    if (inb > ROOM) { fail(name ": its arguments take " inb " bytes, more than the " ROOM " a call can carry"); next }
    # The requires clauses, checked before the call
    nr = 0
    c = $0
    if (match(c, /"contracts":\[[^]]*\]/)) {
        c = substr(c, RSTART + 13, RLENGTH - 14)
        while (match(c, /"([^"\\]|\\.)*"/)) {
            cl = substr(c, RSTART + 1, RLENGTH - 2)
            c = substr(c, RSTART + RLENGTH)
            gsub(/\\"/, "\"", cl); gsub(/\\\\/, "\\", cl)
            if (cl ~ /^requires[ \t]/) { nr++; R_text[nx, nr] = trim(substr(cl, 9)) }
        }
    }
    X_nr[nx] = nr
    # A T[] is decoded into an array of MOST elements, which a requires about it would see instead
    for (r = 1; r <= nr; r++) for (j = 1; j <= np; j++)
        if (P_count[nx, j] < 0 && names(R_text[nx, r], P_name[nx, j])) { fail(name ": a requires about its T[] parameter " P_name[nx, j] " cannot be checked yet"); next }
}

# ---- The bind form ----

# The next word of the input into target (a declaration, or an element), refusing what is missing or out of the type's range
function fahr_take(x, j, w, target, refuse, ind) {
    print ind "if (not fahr_bind_has(8))" refuse
    if (P_kind[x, j] == "int" && P_signed[x, j] || P_kind[x, j] == "bool" || P_kind[x, j] == "f64")
        print ind "modulo i64 " w " = fahr_bind_next() as bits modulo i64;"
    else
        print ind "modulo u64 " w " = fahr_bind_next();"
    if (P_kind[x, j] == "int") {
        if (P_lo[x, j] != "") print ind "if (not (" w " in " P_lo[x, j] ".." P_hi[x, j] "))" refuse
        else if (P_bits[x, j] < 64) print ind "if (not (" w " in " lo_of(P_bits[x, j], P_signed[x, j]) ".." hi_of(P_bits[x, j], P_signed[x, j]) "))" refuse
        if (!P_signed[x, j] && P_bits[x, j] == 64) print ind target " = " w " as bits " P_base[x, j] ";"
        else print ind target " = " w " as " P_base[x, j] ";"
    } else if (P_kind[x, j] == "bool") {
        print ind "if (not (" w " in 0..2))" refuse
        print ind target " = " w " == 1;"
    } else {
        print ind target " = " w " as bits f64;"
    }
}

# A value as the modulo u64 word that carries it
function fahr_word(kind, bits, signed, v) {
    if (kind == "bool") return "fahr_bind_bit(" v ")"
    if (kind == "f64" || !signed && bits == 64) return v " as bits modulo u64"
    return "(" v " as modulo i64) as bits modulo u64"
}

# The array lent to edit back into the answer: how many elements, then each, as far as count
function fahr_back(x, j, count, len,    e, k) {
    k = "fahr_k" j; e = "fahr_e" j
    print "    fahr_ok = fahr_ok and fahr_bind_put(" count " as modulo u64);"
    print "    for (panic i64 " k " = 0; " k " < " count "; " k "++) {"
    print "        if (" k " in 0.." len ") {"
    print "            " (P_kind[x, j] == "int" ? P_base[x, j] : P_kind[x, j]) " " e " = " P_name[x, j] "[" k "];"
    # An element Undefined after the call: the answer is FAHR_UNDEFINED, as for a result
    if (P_kind[x, j] == "int" && P_mode[x, j] == "panic" && P_signed[x, j]) print "            if (" e " is Undefined) { ret fahr_bind_say(1, 0, false); }"
    print "            fahr_ok = fahr_ok and fahr_bind_put(" fahr_word(P_kind[x, j], P_bits[x, j], P_signed[x, j], e) ");"
    print "        }"
    print "    }"
}

function fahr_out(    x, j, n, size, args, refuse, any_str_in, any_str_out, outn) {
    any_str_in = 0; any_str_out = 0; outn = 24
    for (x = 1; x <= nx; x++) {
        if (X_rkind[x] == "str") any_str_out = 1
        for (j = 1; j <= X_np[x]; j++) if (P_kind[x, j] == "str") any_str_in = 1
        if (16 + X_outb[x] > outn) outn = 16 + X_outb[x]
    }
    for (x = 1; x <= AG_n; x++) if (ty_has_str(AG[x], 0)) { any_str_in = 1; any_str_out = 1 }
    for (x = 1; x <= nx; x++) if (X_rkind[x] == "agg") outn = OUTROOM
    if (any_str_out) outn = OUTROOM
    print ""
    print "// What frc bind adds. Written by frc bind: do not edit."
    print "host modulo i64 fahr_bind(read modulo u8[] data, edit modulo u8[] into) = 32;"
    print ""
    print "global {"
    print "    ngc modulo u8[4096] fahr_bind_in;"
    print "    ngc panic i64 in 0..4097 fahr_at = 0;"
    print "    ngc panic i64 in 0..4097 fahr_len = 0;"
    print "    ngc modulo u8[" outn "] fahr_bind_out;"
    print "    ngc panic i64 in 0.." outn + 1 " fahr_out_at = 0;"
    print "}"
    print ""
    print "ngc modulo u64 fahr_bind_word(panic i64 in 0..4089 at) {"
    print "    modulo u64 w = 0;"
    print "    for (panic i64 i = 7; i >= 0; i--) {"
    print "        w = (w << 8) || (fahr_bind_in[at + i] as modulo u64);"
    print "    }"
    print "    ret w;"
    print "}"
    print ""
    print "// Whether n more bytes of the input are there"
    print "ngc bool fahr_bind_has(panic i64 in 0..4097 n) {"
    print "    ret fahr_at + n <= fahr_len;"
    print "}"
    print ""
    print "ngc void fahr_bind_skip(panic i64 in 0..4097 n) {"
    print "    panic i64 at = fahr_at + n;"
    print "    if (at in 0..4097) { fahr_at = at; }"
    print "}"
    print ""
    print "ngc modulo u64 fahr_bind_next() {"
    print "    panic i64 at = fahr_at;"
    print "    if (not (at in 0..4089)) { ret 0; }"
    print "    fahr_at = at + 8;"
    print "    ret fahr_bind_word(at);"
    print "}"
    print ""
    print "ngc modulo u64 fahr_bind_bit(bool b) {"
    print "    if (b) { ret 1; }"
    print "    ret 0;"
    print "}"
    if (any_str_in) {
        print ""
        print "// Whether the n bytes of the input from at are UTF-8: no byte that cannot start a code point, no long form, no surrogate"
        print "ngc bool fahr_bind_utf8(panic i64 in 0..4097 at, panic i64 in 0..4097 n) {"
        print "    panic i64 in 0..4 more = 0;"
        print "    modulo u8 lo = 128;"
        print "    modulo u8 hi = 191;"
        print "    for (panic i64 i = at; i < at + n; i++) {"
        print "        if (not (i in 0..4096)) { ret false; }"
        print "        modulo u8 b = fahr_bind_in[i];"
        print "        if (more > 0) {"
        print "            if (b < lo or b > hi) { ret false; }"
        print "            lo = 128;"
        print "            hi = 191;"
        print "            more = more - 1;"
        print "        } else if (b >= 194 and b <= 223) {"
        print "            more = 1;"
        print "        } else if (b >= 224 and b <= 239) {"
        print "            more = 2;"
        print "            if (b == 224) { lo = 160; }"
        print "            if (b == 237) { hi = 159; }"
        print "        } else if (b >= 240 and b <= 244) {"
        print "            more = 3;"
        print "            if (b == 240) { lo = 144; }"
        print "            if (b == 244) { hi = 143; }"
        print "        } else if (b >= 128) {"
        print "            ret false;"
        print "        }"
        print "    }"
        print "    ret more == 0;"
        print "}"
    }
    print ""
    print "ngc bool fahr_bind_put(modulo u64 w) {"
    print "    panic i64 at = fahr_out_at;"
    print "    if (not (at in 0.." outn - 7 ")) { ret false; }"
    print "    modulo u64 v = w;"
    print "    for (panic i64 i = 0; i < 8; i++) {"
    print "        fahr_bind_out[at + i] = (v && 255) as modulo u8;"
    print "        v = v >> 8;"
    print "    }"
    print "    fahr_out_at = at + 8;"
    print "    ret true;"
    print "}"
    if (any_str_out) {
        print ""
        print "ngc bool fahr_bind_byte(modulo u8 b) {"
        print "    panic i64 at = fahr_out_at;"
        print "    if (not (at in 0.." outn ")) { ret false; }"
        print "    fahr_bind_out[at] = b;"
        print "    fahr_out_at = at + 1;"
        print "    ret true;"
        print "}"
        print ""
        print "// A str: its length, then its bytes, as UTF-8 has its code points"
        print "ngc bool fahr_bind_put_str(read str s) {"
        print "    bool ok = fahr_bind_put(s.len as bits modulo u64);"
        print "    for (panic i64 c in s) {"
        print "        if (c < 128) {"
        print "            ok = ok and fahr_bind_byte(c as modulo u8);"
        print "        } else if (c < 2048) {"
        print "            ok = ok and fahr_bind_byte((192 + c / 64) as modulo u8) and fahr_bind_byte((128 + c % 64) as modulo u8);"
        print "        } else if (c < 65536) {"
        print "            ok = ok and fahr_bind_byte((224 + c / 4096) as modulo u8) and fahr_bind_byte((128 + c / 64 % 64) as modulo u8)"
        print "                and fahr_bind_byte((128 + c % 64) as modulo u8);"
        print "        } else {"
        print "            ok = ok and fahr_bind_byte((240 + c / 262144) as modulo u8) and fahr_bind_byte((128 + c / 4096 % 64) as modulo u8)"
        print "                and fahr_bind_byte((128 + c / 64 % 64) as modulo u8) and fahr_bind_byte((128 + c % 64) as modulo u8);"
        print "        }"
        print "    }"
        print "    ret ok;"
        print "}"
    }
    print ""
    print "// The answer, as long as it is"
    print "ngc i64 in 0..8 fahr_bind_send() {"
    print "    modulo u8[8] none = 0;"
    print "    modulo i64 r = fahr_bind(fahr_bind_view(fahr_bind_out, fahr_out_at), none);"
    print "    ret 1;"
    print "}"
    print ""
    print "// 1, the status, and a word for it: the value, or which argument was refused"
    print "ngc i64 in 0..8 fahr_bind_say(modulo u64 status, modulo u64 value, bool has_value) {"
    print "    fahr_out_at = 0;"
    print "    bool ok = fahr_bind_put(1) and fahr_bind_put(status);"
    print "    if (has_value) { ok = fahr_bind_put(value); }"
    print "    ret fahr_bind_send();"
    print "}"
    fb_types()
    for (x = 1; x <= nx; x++) {
        print ""
        print "ngc i64 in 0..8 fahr_bind_" x "() {"
        if (AG_n > 0) {
            print "    fahr_bad = false;"
            print "    fahr_undef = false;"
        }
        args = ""
        for (j = 1; j <= X_np[x]; j++) {
            refuse = " { ret fahr_bind_say(2, " (j - 1) ", true); }"
            n = P_count[x, j]
            if (P_kind[x, j] == "agg") {
                print "    " P_type[x, j] " " P_name[x, j] " = fahr_bind_get_" P_ty[x, j] "();"
                print "    if (fahr_bad)" refuse
                args = args (j > 1 ? ", " : "") P_name[x, j]
            } else if (P_kind[x, j] == "str") {
                print "    if (not fahr_bind_has(8))" refuse
                print "    modulo u64 fahr_w" j " = fahr_bind_next();"
                print "    if (not (fahr_w" j " in 0.." ROOM + 1 "))" refuse
                print "    panic i64 in 0.." ROOM + 1 " fahr_n" j " = fahr_w" j " as panic i64;"
                print "    if (not fahr_bind_has(fahr_n" j "))" refuse
                print "    if (not fahr_bind_utf8(fahr_at, fahr_n" j "))" refuse
                print "    str " P_name[x, j] " = fahr_bind_text(fahr_bind_in, fahr_at, fahr_n" j ");"
                print "    fahr_bind_skip(fahr_n" j ");"
                args = args (j > 1 ? ", " : "") P_name[x, j]
            } else if (n == 0) {
                fahr_take(x, j, "fahr_w" j, P_type[x, j] " " P_name[x, j], refuse, "    ")
                args = args (j > 1 ? ", " : "") P_name[x, j]
            } else {
                size = n > 0 ? n : MOST
                print "    " P_type[x, j] "[" size "] " P_name[x, j] " = 0;"
                print "    if (not fahr_bind_has(8))" refuse
                print "    modulo u64 fahr_c" j " = fahr_bind_next();"
                if (n > 0) {
                    print "    if (fahr_c" j " != " n ")" refuse
                    print "    for (panic i64 fahr_i" j " = 0; fahr_i" j " < " n "; fahr_i" j "++) {"
                } else {
                    print "    if (not (fahr_c" j " in 0.." MOST + 1 "))" refuse
                    print "    panic i64 in 0.." MOST + 1 " fahr_n" j " = fahr_c" j " as panic i64;"
                    print "    for (panic i64 fahr_i" j " = 0; fahr_i" j " < fahr_n" j "; fahr_i" j "++) {"
                }
                print "        if (not (fahr_i" j " in 0.." size "))" refuse
                fahr_take(x, j, "fahr_w" j, P_name[x, j] "[fahr_i" j "]", refuse, "        ")
                print "    }"
                if (n > 0) args = args (j > 1 ? ", " : "") P_name[x, j]
                else args = args (j > 1 ? ", " : "") "fahr_bind_view(" P_name[x, j] ", fahr_n" j ")"
            }
        }
        # More input than its arguments: FAHR_BAD_INPUT
        print "    if (fahr_at != fahr_len) { ret fahr_bind_say(4, 0, false); }"
        for (r = 1; r <= X_nr[x]; r++) print "    if (not (" R_text[x, r] ")) { ret fahr_bind_say(2, " X_np[x] ", true); }"
        if (X_rkind[x] == "void") print "    " X_name[x] "(" args ");"
        else {
            print "    " X_rtype[x] " fahr_res = " X_name[x] "(" args ");"
            if (X_rkind[x] == "int" && X_rmode[x] == "panic") print "    if (fahr_res is Undefined) { ret fahr_bind_say(1, 0, false); }"
        }
        if (X_edits[x] == 0 && X_rkind[x] != "str" && X_rkind[x] != "agg") {
            if (X_rkind[x] == "void") print "    ret fahr_bind_say(0, 0, false);"
            else print "    ret fahr_bind_say(0, " fahr_word(X_rkind[x], X_rbits[x], X_rsigned[x], "fahr_res") ", true);"
        } else {
            # The answer word by word: 1, the status 0, the result, then each array lent to edit as it is now
            print "    fahr_out_at = 0;"
            print "    bool fahr_ok = fahr_bind_put(1) and fahr_bind_put(0);"
            if (X_rkind[x] == "str") print "    fahr_ok = fahr_ok and fahr_bind_put_str(fahr_res);"
            else if (X_rkind[x] == "agg") {
                fb_put(X_rty[x], "fahr_res", "    ", "r")
                print "    if (fahr_undef) { ret fahr_bind_say(1, 0, false); }"
            }
            else if (X_rkind[x] != "void") print "    fahr_ok = fahr_ok and fahr_bind_put(" fahr_word(X_rkind[x], X_rbits[x], X_rsigned[x], "fahr_res") ");"
            for (j = 1; j <= X_np[x]; j++) if (P_pass[x, j] == "edit") {
                if (P_count[x, j] > 0) fahr_back(x, j, P_count[x, j], P_count[x, j])
                else fahr_back(x, j, "fahr_n" j, MOST)
            }
            # Too long for the buffer: FAHR_TOO_LARGE
            print "    if (not fahr_ok) { ret fahr_bind_say(3, 0, false); }"
            print "    ret fahr_bind_send();"
        }
        print "}"
    }
    print ""
    print "ngc i64 in 0..8 main() {"
    print "    modulo u8[8] fahr_pull = 0;"
    print "    modulo i64 fahr_id = fahr_bind(fahr_pull, fahr_bind_in);"
    print "    if (fahr_id == 0) { ret 0; }"
    print "    modulo u64 fahr_n = fahr_bind_word(0);"
    print "    if (not (fahr_n in 0.." ROOM + 1 ")) { ret 3; }"
    print "    fahr_len = (fahr_n as panic i64) + 8;"
    print "    fahr_at = 8;"
    for (x = 1; x <= nx; x++) print "    if (fahr_id == " x ") { ret fahr_bind_" x "(); }"
    print "    ret 3;"
    print "}"
}

# ---- C ----

# A Fahr name that is a word of C, or one the glue uses, gets a _ after it.
function cname(n) {
    if (n ~ /^(auto|break|case|char|const|continue|default|do|double|else|enum|extern|float|for|goto|if|inline|int|long|register|restrict|return|short|signed|sizeof|static|struct|switch|typedef|union|unsigned|void|volatile|while|bool|true|false|out|fahr_self|m|p|i)$/) return n "_"
    return n
}

function cparams(x,    j, s, v) {
    s = prefix "_module *fahr_self"
    for (j = 1; j <= X_np[x]; j++) {
        v = cname(P_name[x, j])
        if (P_kind[x, j] == "agg") s = s ", const " ty_c(P_ty[x, j]) " *" v
        else if (P_kind[x, j] == "str") s = s ", const char *" v ", size_t " v "_len"
        else if (P_count[x, j] == 0) s = s ", " ctype(P_kind[x, j], P_bits[x, j], P_signed[x, j]) " " v
        else {
            s = s ", " (P_pass[x, j] == "edit" ? "" : "const ") ctype(P_kind[x, j], P_bits[x, j], P_signed[x, j]) " *" v
            if (P_count[x, j] < 0) s = s ", size_t " v "_count"
        }
    }
    if (X_rkind[x] == "agg") s = s ", " ty_c(X_rty[x]) " *out"
    else if (X_rkind[x] != "void") s = s ", " ctype(X_rkind[x], X_rbits[x], X_rsigned[x]) " *out"
    return s
}

function h_out(    x, j, g, v) {
    g = toupper(prefix)
    gsub(/[^A-Z0-9_]/, "_", g)
    print "/* " prefix ".h: the module " module " from " source ", bound by frc bind. Do not edit: run frc bind again. */"
    print "#ifndef FAHR_BIND_" g "_H"
    print "#define FAHR_BIND_" g "_H"
    print ""
    print "#include <stdbool.h>"
    print "#include <stddef.h>"
    print "#include <stdint.h>"
    print "#include \"fahr_rt.h\""
    print ""
    print "typedef struct " prefix "_module " prefix "_module;"
    if (AG_n > 0) {
        print ""
        print "/* The structs, enums, options and results the functions take and give. */"
        c_types()
    }
    print ""
    print "/* The capabilities the module asks for, besides the bind capability. Each is granted with fahr_grant, or a call that reaches it"
    print "   ends with FAHR_NO_CAPABILITY. */"
    printf "#define %s_CAPABILITIES \"%s\"\n", g, caps_text
    print ""
    print "/* One instance of the module, set up once: its globals keep their values from one call to the next. */"
    print "fahr_status " prefix "_open(const fahr_options *opts, " prefix "_module **out);"
    print "/* The handle stays, and says FAHR_CLOSED; nanoFahr frees the instance with every other one, at fahr_clear. */"
    print "void " prefix "_close(" prefix "_module *m);"
    print "/* Back to the state just after open. */"
    print "fahr_status " prefix "_reset(" prefix "_module *m);"
    print "/* After FAHR_OUT_OF_FUEL: run on with fuel more; the result goes where the call that ran out was told to put it. */"
    print "fahr_status " prefix "_resume(" prefix "_module *m, uint64_t fuel);"
    print "/* How the last call ended. */"
    print "const fahr_error *" prefix "_error(const " prefix "_module *m);"
    print "/* The module for the bytes layer, fahr_call. */"
    print "fahr_module *" prefix "_base(" prefix "_module *m);"
    for (x = 1; x <= nx; x++) {
        print ""
        print "/* " X_sig[x] ", export " x "."
        for (j = 1; j <= X_np[x]; j++) {
            v = cname(P_name[x, j])
            if (P_kind[x, j] == "str") print "   " v ": " v "_len bytes of UTF-8; FAHR_REFUSED if they are not."
            else if (P_count[x, j] > 0 && P_pass[x, j] == "edit") print "   " v ": " P_count[x, j] " values, read and written back when the call ends with FAHR_OK."
            else if (P_count[x, j] > 0) print "   " v ": " P_count[x, j] " values."
            else if (P_count[x, j] < 0 && P_pass[x, j] == "edit") print "   " v ": " v "_count values, " MOST " at most, read and written back when the call ends with FAHR_OK."
            else if (P_count[x, j] < 0) print "   " v ": " v "_count values, " MOST " at most."
        }
        if (X_rkind[x] == "str") print "   out: on FAHR_OK, the str it gives, in memory the glue allocated, with a 0 after it: free out->data with fahr_free."
        else if (X_rkind[x] == "agg" && ty_has_str(X_rty[x], 0)) print "   out: on FAHR_OK, what it gives; the str in it are in memory the glue allocated: free them with " ty_c(X_rty[x]) "_free."
        for (j = 1; j <= X_np[x]; j++) if (P_kind[x, j] == "agg" && ty_has_str(P_ty[x, j], 0)) print "   " cname(P_name[x, j]) ": each str in it is UTF-8, or FAHR_REFUSED."
        for (r = 1; r <= X_nr[x]; r++) print "   requires " R_text[x, r] ": FAHR_REFUSED with param " X_np[x] " when it does not hold."
        if (X_var[x]) print "   The arguments, encoded, take " ROOM " bytes at most: FAHR_TOO_LARGE past that."
        print "*/"
        print "fahr_status " prefix "_" X_name[x] "(" cparams(x) ");"
    }
    print ""
    print "#endif"
}

function encode(kind, signed, v) {
    if (kind == "bool") return "(uint64_t)(" v " ? 1 : 0)"
    if (kind == "f64") return "fahr_f64_bits(" v ")"
    if (signed) return "(uint64_t)(int64_t)" v
    return "(uint64_t)" v
}

# The word at src into dst, as the C type
function c_take(kind, bits, signed, src, dst, ind,    t) {
    t = ctype(kind, bits, signed)
    if (kind == "bool") print ind dst " = fahr_get64(" src ") != 0;"
    else if (kind == "f64") print ind "{ uint64_t v = fahr_get64(" src "); memcpy(&" dst ", &v, 8); }"
    else if (signed) print ind dst " = (" t ")(int64_t)fahr_get64(" src ");"
    else print ind dst " = (" t ")fahr_get64(" src ");"
}

function c_out(    x, j, v, t, c, maxin, maxout, maxp, sizes, uses_f64, any_var, any_str) {
    print "/* " prefix ".c: the module " module " from " source ", bound by frc bind. Do not edit: run frc bind again. */"
    print "#include \"" prefix ".h\""
    print ""
    print "#include <stdlib.h>"
    print "#include <string.h>"
    print ""
    maxin = 8; maxout = 8; maxp = 1; any_var = 0; any_str = 0
    for (x = 1; x <= nx; x++) {
        if (X_inb[x] > maxin) maxin = X_inb[x]
        if (X_outb[x] > maxout) maxout = X_outb[x]
        if (X_np[x] > maxp) maxp = X_np[x]
        if (X_var[x]) any_var = 1
        if (X_rkind[x] == "str" || X_rkind[x] == "agg") any_str = 1
    }
    if (any_var) maxin = ROOM
    if (any_str) maxout = OUTROOM - 16
    print "static const uint8_t code_bytes[] = {" code_text "};"
    print "static const uint8_t data_bytes[] = {" (data_text == "" ? "0" : data_text) "};"
    print "static const uint32_t caps[] = {" caps_list "};"
    print ""
    sizes = ""
    for (x = 1; x <= nx; x++) sizes = sizes (x > 1 ? ", " : "") (X_var[x] ? "FAHR_IN_ANY" : X_inb[x])
    print "static const uint64_t in_bytes[] = {" sizes "};"
    print ""
    print "static const fahr_image image = {"
    print "    code_bytes, " code_len ", data_bytes, " data_len ", " mem_size ", " io_cap ", caps, " ncaps ", " modules ", " bind_pc ", " nx ","
    print "    in_bytes"
    print "};"
    print ""
    print "struct " prefix "_module {"
    print "    fahr_module *base;"
    print "    uint8_t args[" maxin "];"
    print "    uint8_t result[" maxout "];"
    print "    size_t result_len;"
    print "    /* What the call that is running puts back, and where: its result, and the arrays it lends to edit and their counts */"
    print "    fahr_status (*decode)(struct " prefix "_module *m);"
    print "    void *out;"
    print "    void *edit[" maxp "];"
    print "    size_t count[" maxp "];"
    print "};"
    print ""
    uses_f64 = 0
    for (x = 1; x <= nx; x++) for (j = 1; j <= X_np[x]; j++) if (P_kind[x, j] == "f64") uses_f64 = 1
    if (F64_in) uses_f64 = 1
    if (uses_f64) {
        print "static inline uint64_t fahr_f64_bits(double d)"
        print "{"
        print "    uint64_t v;"
        print "    memcpy(&v, &d, 8);"
        print "    return v;"
        print "}"
        print ""
    }
    c_codec()
    print "fahr_status " prefix "_open(const fahr_options *opts, " prefix "_module **out)"
    print "{"
    print "    fahr_status s;"
    print "    " prefix "_module *m = calloc(1, sizeof *m);"
    print "    *out = NULL;"
    print "    if (m == NULL) {"
    print "        return FAHR_NO_ROOM;"
    print "    }"
    print "    s = fahr_open(&image, opts, &m->base);"
    print "    if (s != FAHR_OK) {"
    print "        free(m);"
    print "        return s;"
    print "    }"
    print "    *out = m;"
    print "    return FAHR_OK;"
    print "}"
    print ""
    print "void " prefix "_close(" prefix "_module *m) { fahr_close(m->base); }"
    print "fahr_status " prefix "_reset(" prefix "_module *m) { return fahr_reset(m->base); }"
    print "const fahr_error *" prefix "_error(const " prefix "_module *m) { return fahr_last_error(m->base); }"
    print "fahr_module *" prefix "_base(" prefix "_module *m) { return m->base; }"
    print ""
    print "static fahr_status finish(" prefix "_module *m, fahr_status s)"
    print "{"
    print "    if (s != FAHR_OK) {"
    print "        return s;"
    print "    }"
    print "    if (m->decode == NULL) {"
    print "        return m->result_len == 0 ? FAHR_OK : FAHR_BAD_MODULE;"
    print "    }"
    print "    return m->decode(m);"
    print "}"
    print ""
    print "fahr_status " prefix "_resume(" prefix "_module *m, uint64_t fuel)"
    print "{"
    print "    if (fahr_busy()) {"
    print "        return FAHR_BUSY;"
    print "    }"
    print "    return finish(m, fahr_resume(m->base, fuel));"
    print "}"
    for (x = 1; x <= nx; x++) {
        print ""
        if (X_rkind[x] != "void" || X_edits[x] > 0) {
            # The answer is checked whole before anything is written where the caller can see it
            print "static fahr_status decode_" x "(" prefix "_module *m)"
            print "{"
            print "    const uint8_t *r = m->result;"
            print "    size_t n = m->result_len, q = 0;"
            if (X_rkind[x] == "str") {
                print "    uint64_t len;"
                print "    if (n < 8) {"
                print "        return FAHR_BAD_MODULE;"
                print "    }"
                print "    len = fahr_get64(r);"
                print "    if (len > n - 8) {"
                print "        return FAHR_BAD_MODULE;"
                print "    }"
                print "    q = 8 + (size_t)len;"
            } else if (X_rkind[x] == "agg") {
                # Decoded whole into v, and given to the caller only once every edit after it is checked too
                fail_free = ty_has_str(X_rty[x], 0) ? "        " ty_c(X_rty[x]) "_free(&v);\n" : ""
                print "    fahr_status s;"
                print "    " ty_c(X_rty[x]) " v;"
                print "    memset(&v, 0, sizeof v);"
                print "    s = fahr_get_" X_rty[x] "(r, n, &q, &v);"
                print "    if (s != FAHR_OK) {"
                printf "%s", fail_free
                print "        return s;"
                print "    }"
                print "    size_t q0 = q;"
            } else if (X_rkind[x] != "void") print "    q = 8;"
            for (j = 1; j <= X_np[x]; j++) if (P_pass[x, j] == "edit") {
                print "    if (n < q + 8 || fahr_get64(r + q) != m->count[" j - 1 "] || (n - q - 8) / 8 < m->count[" j - 1 "]) {"
                if (X_rkind[x] == "agg") printf "%s", fail_free
                print "        return FAHR_BAD_MODULE;"
                print "    }"
                print "    q += 8 + 8 * m->count[" j - 1 "];"
            }
            print "    if (q != n) {"
            if (X_rkind[x] == "agg") printf "%s", fail_free
            print "        return FAHR_BAD_MODULE;"
            print "    }"
            if (X_rkind[x] == "agg") {
                print "    *(" ty_c(X_rty[x]) " *)m->out = v;"
                print "    q = q0;"
            } else if (X_rkind[x] == "str") {
                print "    {"
                print "        fahr_str *o = m->out;"
                print "        o->data = malloc((size_t)len + 1);"
                print "        if (o->data == NULL) {"
                print "            return FAHR_NO_ROOM;"
                print "        }"
                print "        memcpy(o->data, r + 8, (size_t)len);"
                print "        o->data[len] = 0;"
                print "        o->len = (size_t)len;"
                print "        q = 8 + (size_t)len;"
                print "    }"
            } else if (X_rkind[x] != "void") {
                c_take(X_rkind[x], X_rbits[x], X_rsigned[x], "r", "*(" ctype(X_rkind[x], X_rbits[x], X_rsigned[x]) " *)m->out", "    ")
                print "    q = 8;"
            } else print "    q = 0;"
            for (j = 1; j <= X_np[x]; j++) if (P_pass[x, j] == "edit") {
                t = ctype(P_kind[x, j], P_bits[x, j], P_signed[x, j])
                print "    for (size_t i = 0; i < m->count[" j - 1 "]; i++) {"
                c_take(P_kind[x, j], P_bits[x, j], P_signed[x, j], "r + q + 8 + 8 * i", "((" t " *)m->edit[" j - 1 "])[i]", "        ")
                print "    }"
                print "    q += 8 + 8 * m->count[" j - 1 "];"
            }
            print "    return FAHR_OK;"
            print "}"
            print ""
        }
        print "fahr_status " prefix "_" X_name[x] "(" cparams(x) ")"
        print "{"
        print "    " prefix "_module *m = fahr_self;"
        print "    size_t p = 0;"
        for (j = 1; j <= X_np[x]; j++) if (P_kind[x, j] == "agg") { print "    fahr_status fahr_s;"; break }
        print "    if (fahr_busy()) {"
        print "        return FAHR_BUSY;"
        print "    }"
        for (j = 1; j <= X_np[x]; j++) {
            v = cname(P_name[x, j])
            if (P_kind[x, j] == "agg") {
                print "    if (" v " == NULL) {"
                print "        return FAHR_BAD_INPUT;"
                print "    }"
            } else if (P_kind[x, j] == "str") {
                print "    if (" v " == NULL && " v "_len > 0) {"
                print "        return FAHR_BAD_INPUT;"
                print "    }"
            } else if (P_count[x, j] > 0) {
                print "    if (" v " == NULL) {"
                print "        return FAHR_BAD_INPUT;"
                print "    }"
            } else if (P_count[x, j] < 0) {
                print "    if (" v " == NULL && " v "_count > 0) {"
                print "        return FAHR_BAD_INPUT;"
                print "    }"
                print "    if (" v "_count > " MOST ") {"
                print "        return FAHR_TOO_LARGE;"
                print "    }"
            }
        }
        for (j = 1; j <= X_np[x]; j++) {
            v = cname(P_name[x, j])
            if (P_kind[x, j] == "agg") {
                print "    fahr_s = fahr_put_" P_ty[x, j] "(m->args, sizeof m->args, &p, " v ");"
                print "    if (fahr_s != FAHR_OK) {"
                print "        return fahr_s;"
                print "    }"
            } else if (P_kind[x, j] == "str") {
                print "    if (sizeof m->args - p < 8 || " v "_len > sizeof m->args - p - 8) {"
                print "        return FAHR_TOO_LARGE;"
                print "    }"
                print "    fahr_put64(m->args + p, " v "_len);"
                print "    if (" v "_len > 0) {"
                print "        memcpy(m->args + p + 8, " v ", " v "_len);"
                print "    }"
                print "    p += 8 + " v "_len;"
            } else if (P_count[x, j] == 0) {
                if (X_var[x]) {
                    print "    if (sizeof m->args - p < 8) {"
                    print "        return FAHR_TOO_LARGE;"
                    print "    }"
                }
                print "    fahr_put64(m->args + p, " encode(P_kind[x, j], P_signed[x, j], v) ");"
                print "    p += 8;"
            } else {
                c = P_count[x, j] > 0 ? P_count[x, j] : v "_count"
                if (X_var[x]) {
                    print "    if ((sizeof m->args - p) / 8 < 1 + (size_t)" c ") {"
                    print "        return FAHR_TOO_LARGE;"
                    print "    }"
                }
                print "    fahr_put64(m->args + p, " c ");"
                print "    for (size_t i = 0; i < (size_t)" c "; i++) {"
                print "        fahr_put64(m->args + p + 8 + 8 * i, " encode(P_kind[x, j], P_signed[x, j], v "[i]") ");"
                print "    }"
                print "    p += 8 + 8 * (size_t)" c ";"
            }
        }
        print "    m->decode = " (X_rkind[x] != "void" || X_edits[x] > 0 ? "decode_" x : "NULL") ";"
        print "    m->out = " (X_rkind[x] != "void" ? "out" : "NULL") ";"
        for (j = 1; j <= X_np[x]; j++) if (P_pass[x, j] == "edit") {
            print "    m->edit[" j - 1 "] = " cname(P_name[x, j]) ";"
            print "    m->count[" j - 1 "] = " (P_count[x, j] > 0 ? P_count[x, j] : cname(P_name[x, j]) "_count") ";"
        }
        print "    return finish(m, fahr_call(m->base, " x ", m->args, p, m->result, sizeof m->result, &m->result_len));"
        print "}"
    }
}

function jesc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }

function json_out(    x, j, s, r, k, ptype) {
    printf "{\"what\":\"module\",\"module\":\"%s\",\"source\":\"%s\",\"prefix\":\"%s\",\"bind_pc\":%s,\"bind_cap\":32,\"capabilities\":[%s],\"exports\":%d,\"in_room\":%d}\n", \
        jesc(module), jesc(source), jesc(prefix), bind_pc, caps_list, nx, ROOM
    ty_json_types()
    for (x = 1; x <= nx; x++) {
        s = ""
        for (j = 1; j <= X_np[x]; j++) {
            if (P_kind[x, j] == "agg") {
                s = s (j > 1 ? "," : "") sprintf("{\"name\":\"%s\",\"type\":\"%s\",\"wire\":\"value\",\"value\":%d}", jesc(P_name[x, j]), jesc(P_type[x, j]), P_ty[x, j])
            } else if (P_count[x, j] == 0) {
                s = s (j > 1 ? "," : "") sprintf("{\"name\":\"%s\",\"type\":\"%s\",\"wire\":\"%s\"}", jesc(P_name[x, j]), jesc(P_type[x, j]), wire(P_kind[x, j], P_bits[x, j], P_signed[x, j]))
            } else {
                ptype = P_type[x, j] (P_count[x, j] > 0 ? "[" P_count[x, j] "]" : "[]")
                s = s (j > 1 ? "," : "") sprintf("{\"name\":\"%s\",\"type\":\"%s\",\"wire\":\"array\",\"count\":%s,\"most\":%d,\"element\":\"%s\",\"edit\":%s}", \
                    jesc(P_name[x, j]), jesc(ptype), ((P_count[x, j] > 0) ? P_count[x, j] : "null"), ((P_count[x, j] > 0) ? P_count[x, j] : MOST), \
                    wire(P_kind[x, j], P_bits[x, j], P_signed[x, j]), ((P_pass[x, j] == "edit") ? "true" : "false"))
            }
        }
        r = ""
        for (k = 1; k <= X_nr[x]; k++) r = r (k > 1 ? "," : "") "\"" jesc(R_text[x, k]) "\""
        printf "{\"what\":\"export\",\"no\":%d,\"name\":\"%s\",\"in_bytes\":%s,\"out_bytes\":%s,\"params\":[%s],\"result\":{\"type\":\"%s\",\"wire\":\"%s\"%s,\"undefined\":%s},\"requires\":[%s]}\n", \
            x, jesc(X_name[x]), (X_var[x] ? "null" : X_inb[x]), ((X_var[x] || X_rkind[x] == "str" || X_rkind[x] == "agg") ? "null" : X_outb[x]), s, jesc(X_rtype[x]), \
            (X_rkind[x] == "agg" ? "value" : wire(X_rkind[x], X_rbits[x], X_rsigned[x])), (X_rkind[x] == "agg" ? ",\"value\":" X_rty[x] : ""), \
            (X_rkind[x] == "int" && X_rmode[x] == "panic" || X_rkind[x] == "agg") ? "true" : "false", r
    }
}

BEGIN {
    if (types != "") ty_load(types)
    # The bytes a call's arguments can take: the bind form's input buffer, less the word that says how many there are
    ROOM = 4088
    # The elements a T[] can have: as many words as fit in that
    MOST = 510
    # The answer buffer when a str is given back: the I/O a call has unless fahr.config says otherwise
    OUTROOM = 65536
}

END {
    if (failed) exit 1
    if (nx == 0) { fail("there is nothing to bind"); exit 1 }
    if (what == "fahr") { fahr_out(); exit 0 }
    if (bytecode != "") {
        while ((getline line < bytecode) > 0) {
            split(line, f, " ")
            if (f[1] == "meta") { code_len = f[2]; mem_size = f[3]; io_cap = f[4]; data_len = f[5]; modules = f[6]; bind_pc = f[7] }
            else if (f[1] == "caps") { caps_list = substr(line, 6); ncaps = split(caps_list, cc, ",") }
            else if (f[1] == "code") code_text = code_text (code_text == "" ? "" : ",\n    ") substr(line, 6)
            else if (f[1] == "data") data_text = data_text (data_text == "" ? "" : ",\n    ") substr(line, 6)
        }
        caps_text = ""
        for (i = 1; i <= ncaps; i++) if (cc[i] + 0 != 32) caps_text = caps_text (caps_text == "" ? "" : " ") cc[i]
    }
    if (what == "h") h_out()
    else if (what == "c") c_out()
    else if (what == "json") json_out()
}
