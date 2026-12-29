# The types frc bind reads from frc's signature table (frc/modules.mfahr says its form), and the code for the structs, enums,
# options and results among them: in the bind form, a function that reads each from the input and one that writes it to the answer;
# in C, its type, and a function that encodes it and one that decodes it. bind.awk is the rest of frc bind.
#
# A type is a number: TK its kind (int, bool, f64, str, void, arr, named, opt, res or bad), and as its kind has them TW, TB, TS, TM,
# TR, TLO and THI for an integer, TLEN and TEL for an array (TLEN -1 for T[]), TN for a struct's or an enum's name, and TA and TE for
# an option's or a result's types.

function ty_make(key,    id) {
    if (key in TID) return TID[key]
    id = ++ntypes
    TID[key] = id
    TKEY[id] = key
    return id
}

# The type at TOK[TI], in prefix form; TI goes past it.
function ty_read(    h, id, a, b, open, len, w, mode, ranged, from, to, key, name) {
    h = TOK[TI++]
    if (h == "a") {
        open = TOK[TI++]; len = TOK[TI++]
        a = ty_read()
        id = ty_make("a " open " " len " " TKEY[a])
        TK[id] = "arr"; TLEN[id] = open == 1 ? -1 : len + 0; TEL[id] = a
        return id
    }
    if (h == "o") {
        a = ty_read()
        id = ty_make("o " TKEY[a]); TK[id] = "opt"; TA[id] = a
        return id
    }
    if (h == "r") {
        a = ty_read(); b = ty_read()
        id = ty_make("r " TKEY[a] " " TKEY[b]); TK[id] = "res"; TA[id] = a; TE[id] = b
        return id
    }
    # A list, a map and a function value are read whole, so the record goes on in step, and cannot cross yet.
    if (h == "L") {
        a = ty_read()
        id = ty_make("L " TKEY[a]); TK[id] = "bad"
        return id
    }
    if (h == "M") {
        a = ty_read(); b = ty_read()
        id = ty_make("M " TKEY[a] " " TKEY[b]); TK[id] = "bad"
        return id
    }
    if (h == "F") {
        len = TOK[TI++]
        key = "F " len " " TKEY[ty_read()]
        for (w = 0; w < len + 0; w++) key = key " " TKEY[ty_read()]
        id = ty_make(key); TK[id] = "bad"
        return id
    }
    if (h == "b") { id = ty_make("b"); TK[id] = "bool"; return id }
    if (h == "v") { id = ty_make("v"); TK[id] = "void"; return id }
    if (h == "S") { id = ty_make("S"); TK[id] = "str"; return id }
    if (h == "f") {
        w = TOK[TI++]
        id = ty_make("f " w); TK[id] = w == 3 ? "f64" : "bad"
        return id
    }
    if (h == "i") {
        w = TOK[TI++]; mode = TOK[TI++]; ranged = TOK[TI++]
        from = ""; to = ""
        if (ranged == 1) { from = TOK[TI++]; to = TOK[TI++] }
        key = "i " w " " mode " " ranged (ranged == 1 ? " " from " " to : "")
        id = ty_make(key)
        if (w + 0 > 7) { TK[id] = "bad"; return id }
        TK[id] = "int"; TW[id] = w + 0; TS[id] = w + 0 < 4; TB[id] = 2 ^ (3 + (w % 4))
        TM[id] = MODE[mode + 0]; TR[id] = ranged == 1; TLO[id] = from; THI[id] = to
        return id
    }
    if (h == "s") {
        name = TOK[TI++]
        id = ty_make("s " name); TK[id] = "named"; TN[id] = name
        return id
    }
    id = ty_make("?"); TK[id] = "bad"
    return id
}

# What a named type is, once every record is read: struct or enum
function ty_kind(id) {
    if (TK[id] != "named") return TK[id]
    if (TN[id] in E_nc) return "enum"
    if (TN[id] in S_nf) return "struct"
    return "bad"
}

# Whether a value of this kind is a struct, an enum, an option or a result
function ty_agg(id,    k) { k = ty_kind(id); return k == "struct" || k == "enum" || k == "opt" || k == "res" }

function ty_load(path,    line, n, i, name, nf, nc, k, c, total, head) {
    MODE[0] = ""; MODE[1] = "modulo"; MODE[2] = "clamp"; MODE[3] = "panic"; MODE[4] = "assertive"; MODE[5] = "wassertive"
    while ((getline line < path) > 0) {
        n = split(line, TOK, " ")
        TI = 1
        head = TOK[TI++]
        name = TOK[TI++]
        if (head == "struct") {
            S_clear[name] = TOK[TI++] == 1
            TI++
            nf = TOK[TI++] + 0
            S_nf[name] = nf
            for (k = 1; k <= nf; k++) { S_fname[name, k] = TOK[TI++]; S_fty[name, k] = ty_read() }
        } else if (head == "enum") {
            TI++
            nc = TOK[TI++] + 0
            E_nc[name] = nc
            for (c = 1; c <= nc; c++) {
                E_cname[name, c] = TOK[TI++]
                E_numd[name, c] = TOK[TI++] == 1
                E_num[name, c] = TOK[TI++]
                E_nf[name, c] = TOK[TI++] + 0
            }
            for (c = 1; c <= nc; c++) for (k = 1; k <= E_nf[name, c]; k++) { E_fname[name, c, k] = TOK[TI++]; E_fty[name, c, k] = ty_read() }
        } else if (head == "fn") {
            TI += 2
            FN_np[name] = TOK[TI++] + 0
            FN_rty[name] = ty_read()
            for (k = 1; k <= FN_np[name]; k++) { FN_pass[name, k] = TOK[TI++]; FN_pname[name, k] = TOK[TI++]; FN_pty[name, k] = ty_read() }
        }
    }
    close(path)
}

# The cases of an enum, an option or a result, as one: AC_n, and for each case AC_name, AC_nf, AC_fname and AC_fty
function ty_cases(id,    k, name, c, f) {
    k = ty_kind(id)
    if (k == "opt") {
        AC_n = 2; AC_name[1] = "some"; AC_nf[1] = 1; AC_fname[1, 1] = "value"; AC_fty[1, 1] = TA[id]; AC_name[2] = "none"; AC_nf[2] = 0
    } else if (k == "res") {
        AC_n = 2; AC_name[1] = "ok"; AC_nf[1] = 1; AC_fname[1, 1] = "value"; AC_fty[1, 1] = TA[id]
        AC_name[2] = "err"; AC_nf[2] = 1; AC_fname[2, 1] = "value"; AC_fty[2, 1] = TE[id]
    } else {
        name = TN[id]
        AC_n = E_nc[name]
        for (c = 1; c <= AC_n; c++) {
            AC_name[c] = E_cname[name, c]; AC_nf[c] = E_nf[name, c]
            for (f = 1; f <= AC_nf[c]; f++) { AC_fname[c, f] = E_fname[name, c, f]; AC_fty[c, f] = E_fty[name, c, f] }
        }
    }
}

# The value case c of the enum id has in C: the number the source gives it, or its place from 0 where it gives none
function ty_cval(id, c,    name) {
    name = TN[id]
    return E_numd[name, c] ? E_num[name, c] : c - 1
}

# Whether a value of type id can cross inside a struct, an enum's case, an option or a result, or as one; "" if it can, or why not.
function ty_why(id, depth,    k, name, f, c, why, nc, cn, cf, cfn, cft) {
    if (depth > 16) return "it is nested too deep"
    k = ty_kind(id)
    if (k == "int" || k == "bool" || k == "f64" || k == "str") return ""
    if (k == "arr") {
        if (TLEN[id] < 1) return "a T[] inside a value cannot cross yet"
        if (ty_kind(TEL[id]) == "str" || ty_kind(TEL[id]) == "arr") return "an array of str or of arrays inside a value cannot cross yet"
        return ty_why(TEL[id], depth + 1)
    }
    if (k == "struct") {
        name = TN[id]
        if (!S_clear[name]) return "the struct " name " cannot be cleared, as a range or an enum in it leaves 0 out, so frc bind cannot build one yet"
        for (f = 1; f <= S_nf[name]; f++) { why = ty_why(S_fty[name, f], depth + 1); if (why != "") return why }
        return ""
    }
    if (k == "enum" || k == "opt" || k == "res") {
        if (k == "enum") {
            name = TN[id]
            for (c = 1; c <= E_nc[name]; c++) {
                if (ty_cval(id, c) + 0 < -2147483648 || ty_cval(id, c) + 0 > 2147483647)
                    return "the case " E_cname[name, c] " of " name " is numbered " ty_cval(id, c) ", which a C enum constant cannot hold"
                for (f = 1; f < c; f++) if (ty_cval(id, f) + 0 == ty_cval(id, c) + 0)
                    return "the cases " E_cname[name, f] " and " E_cname[name, c] " of " name " would both be " ty_cval(id, c) " in C, as a case with no number is its place from 0"
            }
        }
        ty_cases(id)
        nc = AC_n
        for (c = 1; c <= nc; c++) { cn[c] = AC_nf[c]; for (f = 1; f <= AC_nf[c]; f++) cft[c, f] = AC_fty[c, f] }
        for (c = 1; c <= nc; c++) for (f = 1; f <= cn[c]; f++) {
            if (ty_kind(cft[c, f]) == "arr") return "an array in an enum's case cannot cross yet"
            why = ty_why(cft[c, f], depth + 1); if (why != "") return why
        }
        return ""
    }
    return "its type cannot cross yet"
}

# A type as Fahr writes it
function ty_fahr(id,    k) {
    k = ty_kind(id)
    if (k == "int") return (TM[id] != "" ? TM[id] " " : "") (TS[id] ? "i" : "u") TB[id] (TR[id] ? " in " TLO[id] ".." THI[id] : "")
    if (k == "bool" || k == "f64" || k == "str" || k == "void") return k
    if (k == "arr") return ty_fahr(TEL[id]) "[" (TLEN[id] < 0 ? "" : TLEN[id]) "]"
    if (k == "opt") return "option<" ty_fahr(TA[id]) ">"
    if (k == "res") return "result<" ty_fahr(TA[id]) ", " ty_fahr(TE[id]) ">"
    return TN[id]
}

# The integer type without its range
function ty_base(id) { return (TM[id] != "" ? TM[id] " " : "") (TS[id] ? "i" : "u") TB[id] }

# A type's part of a C name: i64, str, Point, i64x3, option_i64, result_i64_str
function ty_mangle(id,    k) {
    k = ty_kind(id)
    if (k == "int") return (TS[id] ? "i" : "u") TB[id]
    if (k == "bool" || k == "f64" || k == "str") return k
    if (k == "arr") return ty_mangle(TEL[id]) "x" TLEN[id]
    if (k == "opt") return "option_" ty_mangle(TA[id])
    if (k == "res") return "result_" ty_mangle(TA[id]) "_" ty_mangle(TE[id])
    return TN[id]
}

# Each struct, enum, option and result id needs, after those inside it: AG_n of them in AG
function ty_need(id,    k, name, f, c, nc, cn, cft) {
    k = ty_kind(id)
    if (k == "arr") { ty_need(TEL[id]); return }
    if (!ty_agg(id) || (id in AG_seen)) return
    AG_seen[id] = 1
    if (k == "struct") {
        name = TN[id]
        for (f = 1; f <= S_nf[name]; f++) ty_need(S_fty[name, f])
    } else {
        ty_cases(id)
        nc = AC_n
        for (c = 1; c <= nc; c++) { cn[c] = AC_nf[c]; for (f = 1; f <= AC_nf[c]; f++) cft[c, f] = AC_fty[c, f] }
        for (c = 1; c <= nc; c++) for (f = 1; f <= cn[c]; f++) ty_need(cft[c, f])
    }
    AG[++AG_n] = id
}

# That values of type id go in (dir "in") or come back (dir "out"): USE_in and USE_out for each struct, enum, option and result in it,
# and F64_in when an f64 goes in
function ty_mark(id, dir, depth,    k, name, f, c, nc, cn, cft) {
    if (depth > 16) return
    k = ty_kind(id)
    if (k == "f64" && dir == "in") F64_in = 1
    if (k == "arr") { ty_mark(TEL[id], dir, depth + 1); return }
    if (!ty_agg(id)) return
    if (dir == "in") USE_in[id] = 1; else USE_out[id] = 1
    if (k == "struct") {
        name = TN[id]
        for (f = 1; f <= S_nf[name]; f++) ty_mark(S_fty[name, f], dir, depth + 1)
    } else {
        ty_cases(id)
        nc = AC_n
        for (c = 1; c <= nc; c++) { cn[c] = AC_nf[c]; for (f = 1; f <= AC_nf[c]; f++) cft[c, f] = AC_fty[c, f] }
        for (c = 1; c <= nc; c++) for (f = 1; f <= cn[c]; f++) ty_mark(cft[c, f], dir, depth + 1)
    }
}

# Whether a str is in a value of type id
function ty_has_str(id, depth,    k, name, f, c, nc, cn, cft) {
    if (depth > 16) return 0
    k = ty_kind(id)
    if (k == "str") return 1
    if (k == "arr") return ty_has_str(TEL[id], depth + 1)
    if (k == "struct") {
        name = TN[id]
        for (f = 1; f <= S_nf[name]; f++) if (ty_has_str(S_fty[name, f], depth + 1)) return 1
        return 0
    }
    if (k == "enum" || k == "opt" || k == "res") {
        ty_cases(id)
        nc = AC_n
        for (c = 1; c <= nc; c++) { cn[c] = AC_nf[c]; for (f = 1; f <= AC_nf[c]; f++) cft[c, f] = AC_fty[c, f] }
        for (c = 1; c <= nc; c++) for (f = 1; f <= cn[c]; f++) if (ty_has_str(cft[c, f], depth + 1)) return 1
    }
    return 0
}

# ---- The bind form ----

# The next word into target, checked against the type of the number, bool or f64 id; refuse is what is done when it does not fit.
function fb_take(id, w, target, refuse, ind,    k) {
    k = ty_kind(id)
    print ind "if (not fahr_bind_has(8))" refuse
    if (k == "int" && TS[id] || k == "bool" || k == "f64") print ind "modulo i64 " w " = fahr_bind_next() as bits modulo i64;"
    else print ind "modulo u64 " w " = fahr_bind_next();"
    if (k == "int") {
        if (TR[id]) print ind "if (not (" w " in " TLO[id] ".." THI[id] "))" refuse
        else if (TB[id] < 64) print ind "if (not (" w " in " lo_of(TB[id], TS[id]) ".." hi_of(TB[id], TS[id]) "))" refuse
        if (!TS[id] && TB[id] == 64) print ind target " = " w " as bits " ty_base(id) ";"
        else print ind target " = " w " as " ty_base(id) ";"
    } else if (k == "bool") {
        print ind "if (not (" w " in 0..2))" refuse
        print ind target " = " w " == 1;"
    } else {
        print ind target " = " w " as bits f64;"
    }
}

# A str from the input into target
function fb_text(w, target, refuse, ind) {
    print ind "if (not fahr_bind_has(8))" refuse
    print ind "modulo u64 " w " = fahr_bind_next();"
    print ind "if (not (" w " in 0.." ROOM + 1 "))" refuse
    print ind "panic i64 in 0.." ROOM + 1 " " w "n = " w " as panic i64;"
    print ind "if (not fahr_bind_has(" w "n))" refuse
    print ind "if (not fahr_bind_utf8(fahr_at, " w "n))" refuse
    print ind target " = fahr_bind_text(fahr_bind_in, fahr_at, " w "n);"
    print ind "fahr_bind_skip(" w "n);"
}

# A value of type id from the input into target, which is declared already, as a field or an element is
function fb_into(id, target, refuse, ind, tag,    k, i) {
    k = ty_kind(id)
    if (k == "str") fb_text("fahr_w" tag, target, refuse, ind)
    else if (ty_agg(id)) {
        print ind target " = fahr_bind_get_" id "();"
        print ind "if (fahr_bad)" refuse
    } else if (k == "arr") {
        i = "fahr_i" tag
        print ind "if (not fahr_bind_has(8))" refuse
        print ind "if (fahr_bind_next() != " TLEN[id] ")" refuse
        print ind "for (panic i64 " i " = 0; " i " < " TLEN[id] "; " i "++) {"
        print ind "    if (not (" i " in 0.." TLEN[id] "))" refuse
        fb_into(TEL[id], target "[" i "]", refuse, ind "    ", tag "e")
        print ind "}"
    } else fb_take(id, "fahr_w" tag, target, refuse, ind)
}

# A value of type id, held in v, into the answer; an Undefined number in it sets fahr_undef.
function fb_put(id, v, ind, tag,    k, i) {
    k = ty_kind(id)
    if (k == "str") print ind "fahr_ok = fahr_ok and fahr_bind_put_str(" v ");"
    else if (ty_agg(id)) print ind "fahr_ok = fahr_ok and fahr_bind_put_" id "(" v ");"
    else if (k == "arr") {
        i = "fahr_i" tag
        print ind "fahr_ok = fahr_ok and fahr_bind_put(" TLEN[id] ");"
        print ind "for (panic i64 " i " = 0; " i " < " TLEN[id] "; " i "++) {"
        print ind "    if (" i " in 0.." TLEN[id] ") {"
        fb_put(TEL[id], v "[" i "]", ind "        ", tag "e")
        print ind "    }"
        print ind "}"
    } else if (k == "int" && TM[id] == "panic" && TS[id]) {
        print ind ty_base(id) " fahr_u" tag " = " v ";"
        print ind "if (fahr_u" tag " is Undefined) { fahr_undef = true; } else { fahr_ok = fahr_ok and fahr_bind_put(" fahr_word("int", TB[id], TS[id], "fahr_u" tag) "); }"
    } else print ind "fahr_ok = fahr_ok and fahr_bind_put(" fahr_word(k, TB[id], TS[id], v) ");"
}

# A value of the number, bool, f64 or str type id that no input gave, for an enum's case that has to be made anyway
function fb_any_leaf(id,    k) {
    k = ty_kind(id)
    if (k == "str") return "\"\""
    if (k == "bool") return "false"
    if (k == "f64") return "0.0"
    if (ty_agg(id)) return "fahr_bind_any_" id "()"
    if (TR[id]) return "(" TLO[id] ") as " ty_base(id)
    return "0 as " ty_base(id)
}

# A case made of the values in args: E.case(args), some(x), none, ok(x), err(e)
function fb_make(id, c, args,    k) {
    k = ty_kind(id)
    if (k == "opt" || k == "res") return AC_name[c] (AC_nf[c] > 0 ? "(" args ")" : "")
    return TN[id] "." AC_name[c] (AC_nf[c] > 0 ? "(" args ")" : "")
}

# For each struct, enum, option and result: fahr_bind_any_ID, a value of it; fahr_bind_get_ID, one from the input, with fahr_bad set if
# it is not there or does not fit; and fahr_bind_put_ID, which writes one to the answer.
function fb_types(    a, id, k, name, f, c, args, t, refuse, nc) {
    if (AG_n == 0) return
    print ""
    print "global {"
    print "    ngc bool fahr_bad = false;"
    print "    ngc bool fahr_undef = false;"
    print "}"
    for (a = 1; a <= AG_n; a++) {
        id = AG[a]
        k = ty_kind(id)
        t = ty_fahr(id)
        print ""
        print "ngc " t " fahr_bind_any_" id "() {"
        if (k == "struct") {
            print "    " t " v = 0;"
            print "    ret v;"
        } else {
            ty_cases(id)
            args = ""
            for (f = 1; f <= AC_nf[1]; f++) args = args (f > 1 ? ", " : "") fb_any_leaf(AC_fty[1, f])
            print "    ret " fb_make(id, 1, args) ";"
        }
        print "}"
        print ""
        print "ngc " t " fahr_bind_get_" id "() {"
        if (k == "struct") {
            name = TN[id]
            print "    " t " v = 0;"
            refuse = " { fahr_bad = true; ret v; }"
            for (f = 1; f <= S_nf[name]; f++) fb_into(S_fty[name, f], "v." S_fname[name, f], refuse, "    ", f)
            print "    ret v;"
        } else {
            refuse = " { fahr_bad = true; ret fahr_bind_any_" id "(); }"
            print "    if (not fahr_bind_has(8))" refuse
            print "    modulo u64 c = fahr_bind_next();"
            ty_cases(id)
            nc = AC_n
            for (c = 1; c <= nc; c++) {
                ty_cases(id)
                print "    if (c == " c - 1 ") {"
                args = ""
                for (f = 1; f <= AC_nf[c]; f++) {
                    ty_cases(id)
                    print "        " ty_fahr(AC_fty[c, f]) " fahr_p" f " = " fb_any_leaf(AC_fty[c, f]) ";"
                    fb_into(AC_fty[c, f], "fahr_p" f, refuse, "        ", c "c" f)
                    args = args (f > 1 ? ", " : "") "fahr_p" f
                }
                ty_cases(id)
                print "        ret " fb_make(id, c, args) ";"
                print "    }"
            }
            print "    fahr_bad = true;"
            print "    ret fahr_bind_any_" id "();"
        }
        print "}"
        print ""
        print "ngc bool fahr_bind_put_" id "(read " t " v) {"
        print "    bool fahr_ok = true;"
        if (k == "struct") {
            name = TN[id]
            for (f = 1; f <= S_nf[name]; f++) fb_put(S_fty[name, f], "v." S_fname[name, f], "    ", f)
        } else {
            ty_cases(id)
            nc = AC_n
            print "    match (v) {"
            for (c = 1; c <= nc; c++) {
                ty_cases(id)
                print "        " AC_name[c] (AC_nf[c] > 0 ? " fahr_c" : "") " => {"
                print "            fahr_ok = fahr_bind_put(" c - 1 ");"
                for (f = 1; f <= AC_nf[c]; f++) { ty_cases(id); fb_put(AC_fty[c, f], "fahr_c." AC_fname[c, f], "            ", c "c" f) }
                print "        }"
            }
            print "    }"
        }
        print "    ret fahr_ok;"
        print "}"
    }
}

# ---- C ----

function ty_c(id,    k) {
    k = ty_kind(id)
    if (k == "int") return (TS[id] ? "int" : "uint") TB[id] "_t"
    if (k == "bool") return "bool"
    if (k == "f64") return "double"
    if (k == "str") return "fahr_str"
    return prefix "_" ty_mangle(id)
}

# A C declaration of name with type id: arrays keep their length
function ty_cdecl(id, name) {
    if (ty_kind(id) == "arr") return ty_cdecl(TEL[id], name "[" TLEN[id] "]")
    return ty_c(id) " " name
}

# The C types, in the header, those inside first
function c_types(    a, id, k, name, f, c, nc, any_payload, cn) {
    for (a = 1; a <= AG_n; a++) {
        id = AG[a]
        k = ty_kind(id)
        cn = ty_c(id)
        print ""
        if (k == "struct") {
            name = TN[id]
            print "/* struct " name " */"
            print "typedef struct " cn " {"
            for (f = 1; f <= S_nf[name]; f++) print "    " ty_cdecl(S_fty[name, f], cname(S_fname[name, f])) ";"
            print "} " cn ";"
        } else if (k == "opt") {
            print "/* " ty_fahr(id) ": value is there when some is true */"
            print "typedef struct " cn " {"
            print "    bool some;"
            print "    " ty_cdecl(TA[id], "value") ";"
            print "} " cn ";"
        } else if (k == "res") {
            print "/* " ty_fahr(id) ": as.ok when ok is true, as.err when it is false */"
            print "typedef struct " cn " {"
            print "    bool ok;"
            print "    union {"
            print "        " ty_cdecl(TA[id], "ok") ";"
            print "        " ty_cdecl(TE[id], "err") ";"
            print "    } as;"
            print "} " cn ";"
        } else {
            ty_cases(id)
            nc = AC_n
            any_payload = 0
            for (c = 1; c <= nc; c++) if (AC_nf[c] > 0) any_payload = 1
            print "/* enum " TN[id] ": each constant is the case's number in the source, or its place from 0 where it has none */"
            if (!any_payload) {
                print "typedef enum " cn " {"
                for (c = 1; c <= nc; c++) print "    " cn "_" AC_name[c] " = " ty_cval(id, c) (c < nc ? "," : "")
                print "} " cn ";"
            } else {
                print "typedef enum " cn "_case {"
                for (c = 1; c <= nc; c++) print "    " cn "_" AC_name[c] " = " ty_cval(id, c) (c < nc ? "," : "")
                print "} " cn "_case;"
                print "typedef struct " cn " {"
                print "    " cn "_case which;"
                print "    union {"
                for (c = 1; c <= nc; c++) if (AC_nf[c] > 0) {
                    printf "        struct {"
                    for (f = 1; f <= AC_nf[c]; f++) printf " %s;", ty_cdecl(AC_fty[c, f], cname(AC_fname[c, f]))
                    print " } " cname(AC_name[c]) ";"
                }
                print "    } as;"
                print "} " cn ";"
            }
        }
        if (ty_has_str(id, 0)) print "/* Frees the str in one that a call gave back. */\nvoid " cn "_free(" cn " *v);"
    }
}

# Whether a C enum stands for the enum id: one with no payload anywhere
function c_plain(id,    c) {
    if (ty_kind(id) != "enum") return 0
    ty_cases(id)
    for (c = 1; c <= AC_n; c++) if (AC_nf[c] > 0) return 0
    return 1
}

# The code that encodes the value v of type id at m->args + *p: fahr_put_ID for a struct, an enum, an option or a result
function c_enc(id, v, ind, tag,    k, i) {
    k = ty_kind(id)
    if (k == "str") {
        print ind "if (" v ".data == NULL && " v ".len > 0) {"
        print ind "    return FAHR_BAD_INPUT;"
        print ind "}"
        print ind "if (room - *p < 8 || " v ".len > room - *p - 8) {"
        print ind "    return FAHR_TOO_LARGE;"
        print ind "}"
        print ind "fahr_put64(buf + *p, " v ".len);"
        print ind "if (" v ".len > 0) {"
        print ind "    memcpy(buf + *p + 8, " v ".data, " v ".len);"
        print ind "}"
        print ind "*p += 8 + " v ".len;"
    } else if (ty_agg(id)) {
        print ind "s = fahr_put_" id "(buf, room, p, &" v ");"
        print ind "if (s != FAHR_OK) {"
        print ind "    return s;"
        print ind "}"
    } else if (k == "arr") {
        i = "i" tag
        print ind "if (room - *p < 8) {"
        print ind "    return FAHR_TOO_LARGE;"
        print ind "}"
        print ind "fahr_put64(buf + *p, " TLEN[id] ");"
        print ind "*p += 8;"
        print ind "for (size_t " i " = 0; " i " < " TLEN[id] "; " i "++) {"
        c_enc(TEL[id], v "[" i "]", ind "    ", tag "e")
        print ind "}"
    } else {
        print ind "if (room - *p < 8) {"
        print ind "    return FAHR_TOO_LARGE;"
        print ind "}"
        print ind "fahr_put64(buf + *p, " encode(k, TS[id], v) ");"
        print ind "*p += 8;"
    }
}

# The code that decodes a value of type id at r + *q, n bytes in all, into v
function c_dec(id, v, ind, tag,    k, i, t) {
    k = ty_kind(id)
    if (k == "str") {
        print ind "if (n - *q < 8 || fahr_get64(r + *q) > n - *q - 8) {"
        print ind "    return FAHR_BAD_MODULE;"
        print ind "}"
        print ind v ".len = (size_t)fahr_get64(r + *q);"
        print ind v ".data = malloc(" v ".len + 1);"
        print ind "if (" v ".data == NULL) {"
        print ind "    return FAHR_NO_ROOM;"
        print ind "}"
        print ind "memcpy(" v ".data, r + *q + 8, " v ".len);"
        print ind v ".data[" v ".len] = 0;"
        print ind "*q += 8 + " v ".len;"
    } else if (ty_agg(id)) {
        print ind "s = fahr_get_" id "(r, n, q, &" v ");"
        print ind "if (s != FAHR_OK) {"
        print ind "    return s;"
        print ind "}"
    } else if (k == "arr") {
        i = "i" tag
        print ind "if (n - *q < 8 || fahr_get64(r + *q) != " TLEN[id] ") {"
        print ind "    return FAHR_BAD_MODULE;"
        print ind "}"
        print ind "*q += 8;"
        print ind "for (size_t " i " = 0; " i " < " TLEN[id] "; " i "++) {"
        c_dec(TEL[id], v "[" i "]", ind "    ", tag "e")
        print ind "}"
    } else {
        print ind "if (n - *q < 8) {"
        print ind "    return FAHR_BAD_MODULE;"
        print ind "}"
        c_take(k, TB[id], TS[id], "r + *q", v, ind)
        print ind "*q += 8;"
    }
}

# The code that frees the str in v, of type id
function c_free(id, v, ind, tag,    k, i) {
    if (!ty_has_str(id, 0)) return
    k = ty_kind(id)
    if (k == "str") { print ind "free(" v ".data);"; print ind v ".data = NULL;" }
    else if (ty_agg(id)) print ind prefix "_" ty_mangle(id) "_free(&" v ");"
    else if (k == "arr") {
        i = "i" tag
        print ind "for (size_t " i " = 0; " i " < " TLEN[id] "; " i "++) {"
        c_free(TEL[id], v "[" i "]", ind "    ", tag "e")
        print ind "}"
    }
}

# The C functions for each struct, enum, option and result: fahr_put_ID, fahr_get_ID and, with a str in it, PREFIX_NAME_free
function c_codec(    a, id, k, name, f, c, nc, cn, sel, mem) {
    for (a = 1; a <= AG_n; a++) {
        id = AG[a]
        k = ty_kind(id)
        cn = ty_c(id)
        if (ty_has_str(id, 0)) {
            print "void " cn "_free(" cn " *v)"
            print "{"
            if (k == "struct") {
                name = TN[id]
                for (f = 1; f <= S_nf[name]; f++) c_free(S_fty[name, f], "v->" cname(S_fname[name, f]), "    ", f)
            } else if (k == "opt") {
                print "    if (v->some) {"
                c_free(TA[id], "v->value", "        ", 1)
                print "    }"
            } else if (k == "res") {
                print "    if (v->ok) {"
                c_free(TA[id], "v->as.ok", "        ", 1)
                print "    } else {"
                c_free(TE[id], "v->as.err", "        ", 2)
                print "    }"
            } else {
                ty_cases(id)
                nc = AC_n
                print "    switch (v->which) {"
                for (c = 1; c <= nc; c++) {
                    ty_cases(id)
                    print "    case " cn "_" AC_name[c] ":"
                    for (f = 1; f <= AC_nf[c]; f++) { ty_cases(id); c_free(AC_fty[c, f], "v->as." cname(AC_name[c]) "." cname(AC_fname[c, f]), "        ", c "c" f) }
                    print "        break;"
                }
                print "    default:"
                print "        break;"
                print "    }"
            }
            print "}"
            print ""
        }
        if (id in USE_in) {
        print "static fahr_status fahr_put_" id "(uint8_t *buf, size_t room, size_t *p, const " cn " *v)"
        print "{"
        print "    fahr_status s = FAHR_OK;"
        if (k == "struct") {
            name = TN[id]
            for (f = 1; f <= S_nf[name]; f++) c_enc(S_fty[name, f], "v->" cname(S_fname[name, f]), "    ", f)
        } else {
            ty_cases(id)
            nc = AC_n
            if (k == "opt") sel = "(v->some ? 0 : 1)"
            else if (k == "res") sel = "(v->ok ? 0 : 1)"
            else if (c_plain(id)) sel = "*v"
            else sel = "v->which"
            if (k == "enum") {
                # The C constant, the source's number, to the case's place, which is what crosses
                print "    uint64_t c;"
                print "    switch (" sel ") {"
                for (c = 1; c <= nc; c++) print "    case " cn "_" AC_name[c] ": c = " c - 1 "; break;"
                print "    default: return FAHR_BAD_INPUT;"
                print "    }"
            } else {
                print "    uint64_t c = " sel ";"
                print "    if (c >= " nc ") {"
                print "        return FAHR_BAD_INPUT;"
                print "    }"
            }
            print "    if (room - *p < 8) {"
            print "        return FAHR_TOO_LARGE;"
            print "    }"
            print "    fahr_put64(buf + *p, c);"
            print "    *p += 8;"
            for (c = 1; c <= nc; c++) {
                ty_cases(id)
                if (AC_nf[c] == 0) continue
                print "    if (c == " c - 1 ") {"
                for (f = 1; f <= AC_nf[c]; f++) {
                    ty_cases(id)
                    if (k == "opt") mem = "v->value"
                    else if (k == "res") mem = (c == 1 ? "v->as.ok" : "v->as.err")
                    else mem = "v->as." cname(AC_name[c]) "." cname(AC_fname[c, f])
                    c_enc(AC_fty[c, f], mem, "        ", c "c" f)
                }
                print "    }"
            }
        }
        print "    return s;"
        print "}"
        print ""
        }
        if (!(id in USE_out)) continue
        print "static fahr_status fahr_get_" id "(const uint8_t *r, size_t n, size_t *q, " cn " *v)"
        print "{"
        print "    fahr_status s = FAHR_OK;"
        if (k == "struct") {
            name = TN[id]
            for (f = 1; f <= S_nf[name]; f++) c_dec(S_fty[name, f], "v->" cname(S_fname[name, f]), "    ", f)
        } else {
            ty_cases(id)
            nc = AC_n
            print "    uint64_t c;"
            print "    if (n - *q < 8) {"
            print "        return FAHR_BAD_MODULE;"
            print "    }"
            print "    c = fahr_get64(r + *q);"
            print "    *q += 8;"
            print "    if (c >= " nc ") {"
            print "        return FAHR_BAD_MODULE;"
            print "    }"
            if (k == "opt") print "    v->some = c == 0;"
            else if (k == "res") print "    v->ok = c == 0;"
            else {
                print "    switch (c) {"
                for (c = 1; c <= nc; c++) print "    case " c - 1 ": " (c_plain(id) ? "*v" : "v->which") " = " cn "_" AC_name[c] "; break;"
                print "    default: break;"
                print "    }"
            }
            for (c = 1; c <= nc; c++) {
                ty_cases(id)
                if (AC_nf[c] == 0) continue
                print "    if (c == " c - 1 ") {"
                for (f = 1; f <= AC_nf[c]; f++) {
                    ty_cases(id)
                    if (k == "opt") mem = "v->value"
                    else if (k == "res") mem = (c == 1 ? "v->as.ok" : "v->as.err")
                    else mem = "v->as." cname(AC_name[c]) "." cname(AC_fname[c, f])
                    c_dec(AC_fty[c, f], mem, "        ", c "c" f)
                }
                print "    }"
            }
        }
        print "    return s;"
        print "}"
        print ""
    }
}

# ---- JSON ----

# How a value of type id crosses: its wire, as bind.json writes it
function ty_json(id,    k) {
    k = ty_kind(id)
    if (k == "int") return "{\"wire\":\"" (TS[id] ? "i" : "u") TB[id] "\"" (TR[id] ? ",\"from\":" TLO[id] ",\"to\":" THI[id] : "") (TM[id] == "panic" && TS[id] ? ",\"undefined\":true" : "") "}"
    if (k == "bool" || k == "f64" || k == "str") return "{\"wire\":\"" k "\"}"
    if (k == "arr") return "{\"wire\":\"array\",\"count\":" TLEN[id] ",\"element\":" ty_json(TEL[id]) "}"
    return "{\"wire\":\"value\",\"type\":" id "}"
}

# One record for each struct, enum, option and result: its fields, or its cases, each with its tag and fields
function ty_json_types(    a, id, k, name, f, c, nc, s, cs) {
    for (a = 1; a <= AG_n; a++) {
        id = AG[a]
        k = ty_kind(id)
        if (k == "struct") {
            name = TN[id]
            s = ""
            for (f = 1; f <= S_nf[name]; f++) s = s (f > 1 ? "," : "") "{\"name\":\"" S_fname[name, f] "\",\"type\":\"" jesc(ty_fahr(S_fty[name, f])) "\",\"crosses\":" ty_json(S_fty[name, f]) "}"
            printf "{\"what\":\"type\",\"type\":%d,\"kind\":\"struct\",\"name\":\"%s\",\"c\":\"%s\",\"fields\":[%s]}\n", id, jesc(ty_fahr(id)), ty_c(id), s
        } else {
            ty_cases(id)
            nc = AC_n
            cs = ""
            for (c = 1; c <= nc; c++) {
                ty_cases(id)
                s = ""
                for (f = 1; f <= AC_nf[c]; f++) { ty_cases(id); s = s (f > 1 ? "," : "") "{\"name\":\"" AC_fname[c, f] "\",\"type\":\"" jesc(ty_fahr(AC_fty[c, f])) "\",\"crosses\":" ty_json(AC_fty[c, f]) "}" }
                ty_cases(id)
                cs = cs (c > 1 ? "," : "") "{\"name\":\"" AC_name[c] "\",\"tag\":" c - 1 (k == "enum" ? ",\"number\":" ty_cval(id, c) : "") ",\"fields\":[" s "]}"
            }
            printf "{\"what\":\"type\",\"type\":%d,\"kind\":\"%s\",\"name\":\"%s\",\"c\":\"%s\",\"cases\":[%s]}\n", id, (k == "opt" ? "option" : k == "res" ? "result" : "enum"), jesc(ty_fahr(id)), ty_c(id), cs
        }
    }
}
