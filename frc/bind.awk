# frc bind: from the functions to bind, as frc doc --json writes them one a line, writes one of
#
#   what=fahr    the bind form's Fahr: the host call, the buffer, a function a export that decodes and checks its arguments, calls it and
#                answers, and a main that asks which export to run
#   what=h       the C header
#   what=c       the C source; bytecode= is a file of "code", "data" and "meta" lines that bind.sh read out of the .nfb
#   what=json    the manifest, one JSON object a line
#
# with module= the module's name, prefix= the C names' prefix and source= the file's name. A function with a type that cannot be bound
# yet is said, on standard error, and the whole run fails. docs/design/bindings.md says what crosses and how.
#
# What crosses so far: integers of 8 to 64 bits in any mode, with or without a range; bool; f64; and a void result.

function fail(msg) { print "frc bind: " msg > "/dev/stderr"; failed = 1 }

function jfield(line, key,    re, v) {
    re = "\"" key "\":\"([^\"\\\\]|\\\\.)*\""
    if (!match(line, re)) return ""
    v = substr(line, RSTART + length(key) + 4, RLENGTH - length(key) - 5)
    gsub(/\\"/, "\"", v); gsub(/\\\\/, "\\", v)
    return v
}

function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }

# A type's text into T_kind (int, bool, f64, void), T_bits, T_signed, T_mode, T_lo, T_hi and T_base (the type without its range);
# 0 if it cannot be bound.
function parse_type(t,    w, n, i, rest) {
    t = trim(t)
    T_kind = ""; T_bits = 0; T_signed = 0; T_mode = ""; T_lo = ""; T_hi = ""; T_base = t
    if (t == "void") { T_kind = "void"; return 1 }
    if (t == "bool") { T_kind = "bool"; return 1 }
    if (t == "f64") { T_kind = "f64"; return 1 }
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

function ctype(kind, bits, signed) {
    if (kind == "bool") return "bool"
    if (kind == "f64") return "double"
    if (kind == "void") return "void"
    return (signed ? "int" : "uint") bits "_t"
}

function wire(kind, bits, signed) {
    if (kind == "int") return (signed ? "i" : "u") bits
    return kind
}

# The bounds a narrow integer has when no range is written
function lo_of(bits, signed) { if (!signed) return 0; return "-" (2 ^ (bits - 1)) }
function hi_of(bits, signed) { return signed ? 2 ^ (bits - 1) : 2 ^ bits }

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
    if (rt == "" || !parse_type(rt)) { fail(name ": its result, " rt ", cannot be bound yet"); next }
    X_rtype[nx] = rt; X_rkind[nx] = T_kind; X_rbits[nx] = T_bits; X_rsigned[nx] = T_signed; X_rmode[nx] = T_mode; X_rbase[nx] = T_base
    # Parameters
    np = 0
    plist = trim(plist)
    if (plist != "") {
        if (plist ~ /[<\[(*]/) { fail(name ": a parameter that is not a number, a bool or an f64 cannot be bound yet"); next }
        m = split(plist, ps, /,/)
        for (j = 1; j <= m; j++) {
            p = trim(ps[j])
            k = split(p, pw, /[ \t]+/)
            pass = ""
            first = 1
            if (pw[1] ~ /^(read|edit|copy)$/) { pass = pw[1]; first = 2 }
            if (pass == "edit") { fail(name ": a parameter lent to edit cannot be bound yet"); next }
            pn = pw[k]
            ptxt = ""
            for (i = first; i < k; i++) ptxt = ptxt (ptxt == "" ? "" : " ") pw[i]
            if (!parse_type(ptxt) || T_kind == "void") { fail(name ": its parameter " pn ", " ptxt ", cannot be bound yet"); next }
            np++
            P_name[nx, np] = pn; P_type[nx, np] = ptxt; P_kind[nx, np] = T_kind; P_bits[nx, np] = T_bits
            P_signed[nx, np] = T_signed; P_mode[nx, np] = T_mode; P_lo[nx, np] = T_lo; P_hi[nx, np] = T_hi; P_base[nx, np] = T_base
        }
    }
    X_np[nx] = np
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
}

function fahr_out() {
    print ""
    print "// What frc bind adds. Written by frc bind: do not edit."
    print "host modulo i64 fahr_bind(read modulo u8[] data, edit modulo u8[] into) = 32;"
    print ""
    print "global {"
    print "    ngc modulo u8[4096] fahr_bind_in;"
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
    print "ngc i64 in 0..8 fahr_bind_say(modulo u64 status, modulo u64 value, bool has_value) {"
    print "    modulo u8[24] out = 0;"
    print "    modulo u8[8] none = 0;"
    print "    modulo u64 s = status;"
    print "    modulo u64 v = value;"
    print "    out[0] = 1;"
    print "    for (panic i64 i = 0; i < 8; i++) {"
    print "        out[8 + i] = (s && 255) as modulo u8;"
    print "        out[16 + i] = (v && 255) as modulo u8;"
    print "        s = s >> 8;"
    print "        v = v >> 8;"
    print "    }"
    print "    modulo i64 r = 0;"
    print "    if (has_value) {"
    print "        r = fahr_bind(out, none);"
    print "    } else {"
    print "        modulo u8[16] short = 0;"
    print "        for (panic i64 i = 0; i < 16; i++) {"
    print "            short[i] = out[i];"
    print "        }"
    print "        r = fahr_bind(short, none);"
    print "    }"
    print "    ret 1;"
    print "}"
    for (x = 1; x <= nx; x++) {
        print ""
        print "ngc i64 in 0..8 fahr_bind_" x "() {"
        args = ""
        for (j = 1; j <= X_np[x]; j++) {
            w = "fahr_w" j
            off = 8 * (j - 1)
            if (P_kind[x, j] == "int" && P_signed[x, j] || P_kind[x, j] == "bool" || P_kind[x, j] == "f64")
                print "    modulo i64 " w " = fahr_bind_word(" off ") as bits modulo i64;"
            else
                print "    modulo u64 " w " = fahr_bind_word(" off ");"
            refuse = " { ret fahr_bind_say(2, " (j - 1) ", true); }"
            if (P_kind[x, j] == "int") {
                if (P_lo[x, j] != "") print "    if (not (" w " in " P_lo[x, j] ".." P_hi[x, j] "))" refuse
                else if (P_bits[x, j] < 64) print "    if (not (" w " in " lo_of(P_bits[x, j], P_signed[x, j]) ".." hi_of(P_bits[x, j], P_signed[x, j]) "))" refuse
                if (!P_signed[x, j] && P_bits[x, j] == 64) print "    " P_type[x, j] " " P_name[x, j] " = " w " as bits " P_base[x, j] ";"
                else print "    " P_type[x, j] " " P_name[x, j] " = " w " as " P_base[x, j] ";"
            } else if (P_kind[x, j] == "bool") {
                print "    if (not (" w " in 0..2))" refuse
                print "    bool " P_name[x, j] " = " w " == 1;"
            } else {
                print "    f64 " P_name[x, j] " = " w " as bits f64;"
            }
            args = args (j > 1 ? ", " : "") P_name[x, j]
        }
        for (r = 1; r <= X_nr[x]; r++) print "    if (not (" R_text[x, r] ")) { ret fahr_bind_say(2, " X_np[x] ", true); }"
        if (X_rkind[x] == "void") {
            print "    " X_name[x] "(" args ");"
            print "    ret fahr_bind_say(0, 0, false);"
        } else {
            print "    " X_rtype[x] " fahr_res = " X_name[x] "(" args ");"
            if (X_rkind[x] == "int" && X_rmode[x] == "panic") print "    if (fahr_res is Undefined) { ret fahr_bind_say(1, 0, false); }"
            if (X_rkind[x] == "bool") {
                print "    modulo u64 fahr_v = 0;"
                print "    if (fahr_res) { fahr_v = 1; }"
                print "    ret fahr_bind_say(0, fahr_v, true);"
            } else if (X_rkind[x] == "f64" || !X_rsigned[x] && X_rbits[x] == 64) {
                print "    ret fahr_bind_say(0, fahr_res as bits modulo u64, true);"
            } else {
                print "    ret fahr_bind_say(0, (fahr_res as modulo i64) as bits modulo u64, true);"
            }
        }
        print "}"
    }
    print ""
    print "ngc i64 in 0..8 main() {"
    print "    modulo u8[8] fahr_pull = 0;"
    print "    modulo i64 fahr_id = fahr_bind(fahr_pull, fahr_bind_in);"
    print "    if (fahr_id == 0) { ret 0; }"
    for (x = 1; x <= nx; x++) print "    if (fahr_id == " x ") { ret fahr_bind_" x "(); }"
    print "    ret 3;"
    print "}"
}

# A Fahr name that is a word of C gets a _ after it.
function cname(n) {
    if (n ~ /^(auto|break|case|char|const|continue|default|do|double|else|enum|extern|float|for|goto|if|inline|int|long|register|restrict|return|short|signed|sizeof|static|struct|switch|typedef|union|unsigned|void|volatile|while|bool|true|false|out|fahr_self|m)$/) return n "_"
    return n
}

function cparams(x,    j, s) {
    s = prefix "_module *fahr_self"
    for (j = 1; j <= X_np[x]; j++) s = s ", " ctype(P_kind[x, j], P_bits[x, j], P_signed[x, j]) " " cname(P_name[x, j])
    if (X_rkind[x] != "void") s = s ", " ctype(X_rkind[x], X_rbits[x], X_rsigned[x]) " *out"
    return s
}

function h_out(    x, j, g) {
    g = toupper(prefix)
    gsub(/[^A-Z0-9_]/, "_", g)
    print "/* " prefix ".h: the module " module " from " source ", bound by frc bind. Do not edit: run frc bind again. */"
    print "#ifndef FAHR_BIND_" g "_H"
    print "#define FAHR_BIND_" g "_H"
    print ""
    print "#include <stdbool.h>"
    print "#include <stdint.h>"
    print "#include \"fahr_rt.h\""
    print ""
    print "typedef struct " prefix "_module " prefix "_module;"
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
        for (r = 1; r <= X_nr[x]; r++) print "   requires " R_text[x, r] ": FAHR_REFUSED with param " X_np[x] " when it does not hold."
        print "*/"
        print "fahr_status " prefix "_" X_name[x] "(" cparams(x) ");"
    }
    print ""
    print "#endif"
}

function encode(x, j, v) {
    if (P_kind[x, j] == "bool") return "(uint64_t)(" v " ? 1 : 0)"
    if (P_kind[x, j] == "f64") return "fahr_f64_bits(" v ")"
    if (P_signed[x, j]) return "(uint64_t)(int64_t)" v
    return "(uint64_t)" v
}

function c_out(    x, j, nw, maxw) {
    print "/* " prefix ".c: the module " module " from " source ", bound by frc bind. Do not edit: run frc bind again. */"
    print "#include \"" prefix ".h\""
    print ""
    print "#include <stdlib.h>"
    print "#include <string.h>"
    print ""
    maxw = 1
    for (x = 1; x <= nx; x++) if (X_np[x] > maxw) maxw = X_np[x]
    print "static const uint8_t code_bytes[] = {" code_text "};"
    print "static const uint8_t data_bytes[] = {" (data_text == "" ? "0" : data_text) "};"
    print "static const uint32_t caps[] = {" caps_list "};"
    print ""
    sizes = ""
    for (x = 1; x <= nx; x++) sizes = sizes (x > 1 ? ", " : "") 8 * X_np[x]
    print "static const uint64_t in_bytes[] = {" sizes "};"
    print ""
    print "static const fahr_image image = {"
    print "    code_bytes, " code_len ", data_bytes, " data_len ", " mem_size ", " io_cap ", caps, " ncaps ", " modules ", " bind_pc ", " nx ","
    print "    in_bytes"
    print "};"
    print ""
    print "struct " prefix "_module {"
    print "    fahr_module *base;"
    print "    uint8_t args[" 8 * maxw "];"
    print "    uint8_t result[8];"
    print "    size_t result_len;"
    print "    void (*decode)(const uint8_t *result, void *out);"
    print "    void *out;"
    print "};"
    print ""
    uses_f64 = 0
    for (x = 1; x <= nx; x++) for (j = 1; j <= X_np[x]; j++) if (P_kind[x, j] == "f64") uses_f64 = 1
    if (uses_f64) {
        print "static uint64_t fahr_f64_bits(double d)"
        print "{"
        print "    uint64_t v;"
        print "    memcpy(&v, &d, 8);"
        print "    return v;"
        print "}"
        print ""
    }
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
    print "    if (s == FAHR_OK && m->decode != NULL) {"
    print "        if (m->result_len != 8) {"
    print "            return FAHR_BAD_MODULE;"
    print "        }"
    print "        m->decode(m->result, m->out);"
    print "    }"
    print "    return s;"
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
        if (X_rkind[x] != "void") {
            t = ctype(X_rkind[x], X_rbits[x], X_rsigned[x])
            print "static void decode_" x "(const uint8_t *r, void *out)"
            print "{"
            print "    uint64_t v = fahr_get64(r);"
            if (X_rkind[x] == "bool") print "    *(bool *)out = v != 0;"
            else if (X_rkind[x] == "f64") print "    memcpy(out, &v, 8);"
            else if (X_rsigned[x]) print "    *(" t " *)out = (" t ")(int64_t)v;"
            else print "    *(" t " *)out = (" t ")v;"
            print "}"
            print ""
        }
        print "fahr_status " prefix "_" X_name[x] "(" cparams(x) ")"
        print "{"
        print "    " prefix "_module *m = fahr_self;"
        print "    if (fahr_busy()) {"
        print "        return FAHR_BUSY;"
        print "    }"
        for (j = 1; j <= X_np[x]; j++) print "    fahr_put64(m->args + " 8 * (j - 1) ", " encode(x, j, cname(P_name[x, j])) ");"
        if (X_rkind[x] != "void") { print "    m->decode = decode_" x ";"; print "    m->out = out;" }
        else { print "    m->decode = NULL;"; print "    m->out = NULL;" }
        print "    return finish(m, fahr_call(m->base, " x ", m->args, " 8 * X_np[x] ", m->result, sizeof m->result, &m->result_len));"
        print "}"
    }
}

function jesc(s) { gsub(/\\/, "\\\\", s); gsub(/"/, "\\\"", s); return s }

function json_out(    x, j, s) {
    printf "{\"what\":\"module\",\"module\":\"%s\",\"source\":\"%s\",\"prefix\":\"%s\",\"bind_pc\":%s,\"bind_cap\":32,\"capabilities\":[%s],\"exports\":%d}\n", \
        jesc(module), jesc(source), jesc(prefix), bind_pc, caps_list, nx
    for (x = 1; x <= nx; x++) {
        s = ""
        for (j = 1; j <= X_np[x]; j++)
            s = s (j > 1 ? "," : "") sprintf("{\"name\":\"%s\",\"type\":\"%s\",\"wire\":\"%s\"}", jesc(P_name[x, j]), jesc(P_type[x, j]), wire(P_kind[x, j], P_bits[x, j], P_signed[x, j]))
        r = ""
        for (k = 1; k <= X_nr[x]; k++) r = r (k > 1 ? "," : "") "\"" jesc(R_text[x, k]) "\""
        printf "{\"what\":\"export\",\"no\":%d,\"name\":\"%s\",\"in_bytes\":%d,\"params\":[%s],\"result\":{\"type\":\"%s\",\"wire\":\"%s\",\"undefined\":%s},\"requires\":[%s]}\n", \
            x, jesc(X_name[x]), 8 * X_np[x], s, jesc(X_rtype[x]), wire(X_rkind[x], X_rbits[x], X_rsigned[x]), (X_rkind[x] == "int" && X_rmode[x] == "panic") ? "true" : "false", r
    }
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
