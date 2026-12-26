#!/bin/sh
# frc repl — an interactive Fahr session. See frc/README.md#frc-repl.
#
# Fahr is a whole-program, checked-and-proved, compiled language: it has no top-level evaluation, every
# statement lives in a function, and output goes through a program's own host calls. So the REPL keeps the
# session as source and recompiles it on every entry:
#
#   * a top-level item (a struct, enum, global, host or function, or an import) is hoisted and kept;
#   * a statement (ends in ; or }), a binding such as `panic i64 x = 3;` included, is appended to a
#     synthesised main() and replayed on every later entry;
#   * a bare expression (no trailing ; ) is shown: its value is printed, and it is not kept.
#
# Each entry rebuilds the whole program from the prelude below + the kept items + a main() of the kept
# statements (+ the one trial entry), checks and proves it the same as `frc build`, runs it in nanoFahr's
# sandbox, and prints only the new output since the previous run (the VM is deterministic, so the replayed
# prefix is identical and is stripped). Nothing here changes what frc or the VM do; it is a launcher tool.
#
# v1 is output only (capability 1, `print`, which the prelude provides). A host call for any other
# capability is refused for now.
launcher=$1   # the resolved frc launcher, used to read, check, build and so run each entry
here=$2
shift 2

exe=$here/../build/frc
[ -x "$exe" ] || { echo "frc: not built yet: run python3 tests/check_frc.py" >&2; exit 2; }
export MFAHR="${MFAHR:-$here/../../microFahr/build}"
[ -x "$MFAHR/nfas" ] && [ -x "$MFAHR/mfrun" ] || { echo "frc: microFahr's nfas and mfrun are not in $MFAHR: build microFahr, or say where they are with MFAHR" >&2; exit 2; }

sess=$(mktemp -d) || exit 2
trap 'rm -rf "$sess"' EXIT
: > "$sess/items.fahr"    # kept top-level items, in the order added
: > "$sess/stmts.fahr"    # kept statements (bindings and effects), in the order entered
: > "$sess/lastout"       # the stdout of the last run of the kept state, to show only new output

# The prelude every synthesised program begins with: print (capability 1) and the value-showing helpers.
# It is ordinary Fahr, checked and proved like any program. __repl_nat makes a non-negative number's
# decimal digits least-significant first with / and % by 10 (which frc proves in range), then prints them
# most-significant first; __repl_show adds the sign and handles the few values outside +/-1e18.
prelude() {
    cat <<'PRELUDE'
@__REPL_LIM (1000000000000000000)
host void print(read panic u8[] text) = 1;
ngc void __repl_putc(panic u8 ch) { panic u8[1] c = 0; c[0] = ch; print(c); }
ngc void __repl_nat(i64 in 0..__REPL_LIM n) {
    panic u8[20] buf = 0;
    i64 in 0..__REPL_LIM x = n;
    for (panic i64 k = 0; k < 20; k++) { panic u8 d = (x % 10) as u8; buf[k] = '0' + d; x = x / 10; }
    bool started = false;
    for (panic i64 k = 0; k < 20; k++) {
        panic i64 idx = 19 - k;
        panic u8 ch = buf[idx];
        if (ch != '0') { started = true; }
        if (started) { __repl_putc(ch); }
    }
    if (not started) { __repl_putc('0'); }
}
ngc void __repl_show(panic i64 v) {
    if (v is Undefined) { __repl_putc('?'); }
    else if (v >= __REPL_LIM) { __repl_putc('+'); }
    else if (v >= 0) { __repl_nat(v); }
    else if (v > 0 - __REPL_LIM) { __repl_putc('-'); i64 in 0..__REPL_LIM m = 0 - v; __repl_nat(m); }
    else { __repl_putc('-'); }
    __repl_putc('\n');
}
ngc void __repl_show_bool(bool b) {
    if (b) { __repl_putc('t'); __repl_putc('r'); __repl_putc('u'); __repl_putc('e'); }
    else { __repl_putc('f'); __repl_putc('a'); __repl_putc('l'); __repl_putc('s'); __repl_putc('e'); }
    __repl_putc('\n');
}
PRELUDE
}

# synth OUT [EXTRA]: the whole program — prelude, kept items, and a main() of the kept statements and,
# if given, the lines in file EXTRA (a trial statement, or a value to show).
synth() {
    { prelude
      cat "$sess/items.fahr"
      printf 'ngc panic i64 main() {\n'
      cat "$sess/stmts.fahr"
      [ -n "$2" ] && cat "$2"
      printf 'ret 0;\n}\n'
    } > "$1"
}

# compile PROG: check, prove and assemble PROG into $sess/a.bin, the same as `frc build`. Diagnostics go to
# $sess/diag. Returns 0 if it built.
compile() {
    "$launcher" build "$1" -o "$sess/a.bin" --concise > "$sess/diag" 2>&1
}

# errors: the error lines of the last compile, with the temp path hidden. Warnings are left out.
errors() {
    grep ': error: ' "$sess/diag" | sed "s#$sess/[a-z]*\.fahr#<repl>#g"
}

# show_new OUTFILE: the bytes of OUTFILE after the length of the last kept run (the new output).
show_new() {
    base=$(wc -c < "$sess/lastout")
    tail -c "+$((base + 1))" "$1"
}

trim() { printf '%s' "$1" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'; }

# A host declaration for a capability other than 1 or 2 is refused in v1.
bad_cap() {
    printf '%s\n' "$1" | grep -qE '^[[:space:]]*host' || return 1
    num=$(printf '%s\n' "$1" | sed -n 's/.*=[[:space:]]*\([0-9][0-9]*\)[[:space:]]*;.*/\1/p')
    [ -n "$num" ] && [ "$num" != 1 ] && [ "$num" != 2 ]
}

add_item() {
    entry=$1
    if printf '%s\n' "$entry" | grep -qE '^[[:space:]]*host\b.*=[[:space:]]*1[[:space:]]*;'; then
        echo "frc repl: print (capability 1) is already available; type print(...) to use it." >&2
        return
    fi
    if bad_cap "$entry"; then
        echo "frc repl: v1 is output only; a host call for a capability other than 1 or 2 is not available yet." >&2
        return
    fi
    if printf '%s\n' "$entry" | grep -qE '(^|[^_[:alnum:]])main[[:space:]]*\('; then
        echo "frc repl: main is the REPL's; enter statements directly and they run in it." >&2
        return
    fi
    cp "$sess/items.fahr" "$sess/items.bak"
    printf '%s\n' "$entry" >> "$sess/items.fahr"
    synth "$sess/prog.fahr"
    if compile "$sess/prog.fahr"; then
        "$sess/a.bin" > "$sess/out" 2>/dev/null
        show_new "$sess/out"
        cp "$sess/out" "$sess/lastout"
    else
        mv "$sess/items.bak" "$sess/items.fahr"
        errors >&2
    fi
}

add_stmt() {
    entry=$1
    cp "$sess/stmts.fahr" "$sess/stmts.bak"
    printf '%s\n' "$entry" >> "$sess/stmts.fahr"
    synth "$sess/prog.fahr"
    if compile "$sess/prog.fahr"; then
        "$sess/a.bin" > "$sess/out" 2>/dev/null
        show_new "$sess/out"
        cp "$sess/out" "$sess/lastout"
    else
        mv "$sess/stmts.bak" "$sess/stmts.fahr"
        errors >&2
    fi
}

# Show a bare expression's value: as an integer, or failing that as a bool. The trial is not kept.
show_expr() {
    entry=$1
    printf 'panic i64 __repl_v = (%s);\n__repl_show(__repl_v);\n' "$entry" > "$sess/extra.fahr"
    synth "$sess/prog.fahr" "$sess/extra.fahr"
    if compile "$sess/prog.fahr"; then
        "$sess/a.bin" > "$sess/out" 2>/dev/null
        show_new "$sess/out"
        return
    fi
    printf 'bool __repl_b = (%s);\n__repl_show_bool(__repl_b);\n' "$entry" > "$sess/extra.fahr"
    synth "$sess/prog.fahr" "$sess/extra.fahr"
    if compile "$sess/prog.fahr"; then
        "$sess/a.bin" > "$sess/out" 2>/dev/null
        show_new "$sess/out"
        return
    fi
    echo "frc repl: could not show that — it is not an integer or bool, or it has an error:" >&2
    errors >&2
}

rebuild_last() {
    synth "$sess/prog.fahr"
    if compile "$sess/prog.fahr"; then
        "$sess/a.bin" > "$sess/lastout" 2>/dev/null
    else
        : > "$sess/lastout"
    fi
}

meta() {
    cmd=$(trim "${1%% *}")
    case "$cmd" in
        :help|:h|:\?)
            cat >&2 <<'HELP'
frc repl — an interactive Fahr session.
  Type a top-level item (struct, enum, global, host, function, import) to keep it.
  Type a statement (ends in ; ), such as  panic i64 x = 3;  to keep it and run it.
  Type an expression, such as  x + x  or  f(10) , to see its value (integers and bools).
  Call print(bytes) for your own output; print (capability 1) is provided.
Meta-commands:
  :list        the items and statements kept so far
  :drop        forget the last statement (or, if none, the last item)
  :reset       forget everything
  :type EXPR   say how EXPR would be shown (int, bool, or neither)
  :help        this
  :quit        leave
HELP
            ;;
        :list)
            echo "--- items ---" >&2; cat "$sess/items.fahr" >&2
            echo "--- statements ---" >&2; cat "$sess/stmts.fahr" >&2
            ;;
        :reset)
            : > "$sess/items.fahr"; : > "$sess/stmts.fahr"; : > "$sess/lastout"
            echo "frc repl: forgotten." >&2
            ;;
        :drop)
            if [ -s "$sess/stmts.fahr" ]; then
                sed '$d' "$sess/stmts.fahr" > "$sess/t" && mv "$sess/t" "$sess/stmts.fahr"
            elif [ -s "$sess/items.fahr" ]; then
                sed '$d' "$sess/items.fahr" > "$sess/t" && mv "$sess/t" "$sess/items.fahr"
            fi
            rebuild_last
            ;;
        :type)
            arg=$(trim "${1#:type}")
            [ -z "$arg" ] && { echo "frc repl: :type EXPR" >&2; return; }
            printf 'panic i64 __repl_v = (%s);\n__repl_show(__repl_v);\n' "$arg" > "$sess/extra.fahr"
            synth "$sess/prog.fahr" "$sess/extra.fahr"
            if compile "$sess/prog.fahr"; then echo "int" >&2; return; fi
            printf 'bool __repl_b = (%s);\n__repl_show_bool(__repl_b);\n' "$arg" > "$sess/extra.fahr"
            synth "$sess/prog.fahr" "$sess/extra.fahr"
            if compile "$sess/prog.fahr"; then echo "bool" >&2; return; fi
            echo "neither (v1 shows integers and bools)" >&2
            ;;
        :quit|:q|:exit)
            exit 0
            ;;
        *)
            echo "frc repl: no such command $cmd (try :help)" >&2
            ;;
    esac
}

process() {
    buf=$1
    t=$(trim "$buf")
    [ -z "$t" ] && return
    case "$t" in
        :*) meta "$t"; return ;;
    esac
    printf '%s\n' "$buf" > "$sess/entry.fahr"
    if "$launcher" read "$sess/entry.fahr" >/dev/null 2>&1; then
        add_item "$buf"
    else
        case "$t" in
            *';'|*'}') add_stmt "$buf" ;;
            *) show_expr "$buf" ;;
        esac
    fi
}

tty=0
[ -t 0 ] && tty=1
if [ "$tty" = 1 ]; then
    echo "frc repl — Fahr $(sed -n 1p "$here/../VERSION" 2>/dev/null). :help for help, :quit to leave." >&2
fi

# Read entries. A line whose braces are not yet balanced is continued onto the next.
buf= open=0
while :; do
    if [ "$tty" = 1 ]; then
        if [ "$open" -gt 0 ] || [ -n "$buf" ]; then printf '  ... ' >&2; else printf 'fahr> ' >&2; fi
    fi
    IFS= read -r line || break
    if [ -z "$buf" ]; then buf=$line; else buf="$buf
$line"; fi
    opens=$(printf '%s' "$line" | tr -cd '{' | wc -c)
    closes=$(printf '%s' "$line" | tr -cd '}' | wc -c)
    open=$((open + opens - closes))
    [ "$open" -lt 0 ] && open=0
    if [ "$open" -gt 0 ]; then continue; fi
    process "$buf"
    buf= open=0
done
[ "$tty" = 1 ] && echo >&2
exit 0
