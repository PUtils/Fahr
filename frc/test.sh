#!/bin/sh
# frc test: runs a Fahr file's tests and says, for each, whether it passes.
#
#   frc test FILE [--json] [--coverage]
#   frc test [FOLDER]                   every *_test.fahr, and tests/*.fahr with a test_ function
#
# A test is a function named test_* that takes nothing and gives back panic i64: 0 passes,
# anything else is the number of the check that failed -- the same idea as tests/own.fahr.
# frc test writes a tiny main that calls one test and gives back its result, builds it, and
# runs it, so a test needs no main of its own and the result rides the program's exit code.
# A file with a main and no test_ functions is run as one test (0 passes, N is the check),
# so tests/own.fahr works as it is.
#
# --json writes one object a test. --coverage then plants one change at a time in the code
# the tests cover and says how many the tests catch (survivors are gaps). The exit code is 0
# when every test passes, 1 when one fails or cannot be built.
launcher=$1
shift
here=$(dirname "$0")

file= json= coverage=
while [ $# -gt 0 ]; do
    case "$1" in
        --json) json=1 ;;
        --coverage) coverage=1 ;;
        -*) echo "frc test: no such option: $1" >&2; exit 2 ;;
        *) [ -z "$file" ] || { echo "frc test: one file or folder at a time" >&2; exit 2; }; file=$1 ;;
    esac
    shift
done

tmpd=$(mktemp -d) || exit 2
cleanup() { rm -rf "$tmpd"; rm -f "$synth"; }
trap cleanup EXIT
tab=$(printf '\t')

# The test_ functions a file declares (no parameters, panic i64), in source order. From
# frc doc --json, which lists every declaration with its signature.
discover() { # FILE
    awk -f "$here/doc.awk" -v json=1 "$1" | awk '
        /"kind":"function"/ {
            name = ""; sig = ""
            if (match($0, /"name":"[^"]*"/)) name = substr($0, RSTART + 8, RLENGTH - 9)
            if (match($0, /"signature":"[^"]*"/)) sig = substr($0, RSTART + 13, RLENGTH - 14)
            if (name ~ /^test_/ && sig ~ /\([ ]*\)/) print name
        }'
}

has_main() { awk -f "$here/doc.awk" -v json=1 "$1" | grep -q '"kind":"function","name":"main"'; }

# Builds SRC and runs it; echoes the program's exit code, or "build" if it will not build.
build_run() { # SRCFILE
    if ! "$launcher" build "$1" -o "$tmpd/t.bin" > "$tmpd/berr" 2>&1; then echo build; return; fi
    "$tmpd/t.bin"; echo $?
}

# Writes, next to FILE, a copy of FILE plus a main that calls test NAME and returns its code
# (next to FILE so fahr.config and any imports still resolve). Echoes the path.
synth_driver() { # FILE NAME
    p=$(dirname "$1")/.frctest.$$.fahr
    { cat "$1"; printf '\nngc panic i64 main() {\n    panic i64 frc_c = %s() else { ret 125; };\n    ret frc_c;\n}\n' "$2"; } > "$p"
    echo "$p"
}

reason() { # RC
    case "$1" in
        0) echo ok ;;
        build) echo "did not build" ;;
        125) echo "returned Undefined" ;;
        126) echo "trapped (an assertive number did not fit, or an index or divisor was wrong)" ;;
        *) echo "returned $1" ;;
    esac
}

# Runs every test in FILE, writing "NAME<TAB>RC" lines to OUT. "(none)" if the file has no tests.
run_file() { # FILE OUT
    f=$1; out=$2; : > "$out"
    ts=$(discover "$f")
    if [ -z "$ts" ]; then
        if has_main "$f"; then printf 'main%s%s\n' "$tab" "$(build_run "$f")" >> "$out"
        else printf '(none)%s-\n' "$tab" >> "$out"; fi
        return
    fi
    if has_main "$f"; then
        echo "frc test: $f defines main as well as test_ functions; remove main, or rename the test_ functions" >&2
        exit 2
    fi
    OLDIFS=$IFS; IFS='
'
    for t in $ts; do
        [ -n "$t" ] || continue
        synth=$(synth_driver "$f" "$t")
        rc=$(build_run "$synth")
        rm -f "$synth"; synth=
        printf '%s%s%s\n' "$t" "$tab" "$rc" >> "$out"
    done
    IFS=$OLDIFS
}

# Reports one file from its results in OUT. Returns 0 iff every test passed.
report_from() { # FILE OUT
    f=$1; out=$2
    ntest=$(awk -F"$tab" '$1!="(none)"' "$out" | grep -c '')
    nfail=$(awk -F"$tab" '$1!="(none)" && $2!="0"' "$out" | grep -c '')
    if [ -n "$json" ]; then
        while IFS="$tab" read -r name rc; do
            [ "$name" = "(none)" ] && continue
            st=fail; [ "$rc" = 0 ] && st=pass
            printf '{"file":"%s","test":"%s","status":"%s","reason":"%s"}\n' "$f" "$name" "$st" "$(reason "$rc")"
        done < "$out"
        [ "$nfail" -eq 0 ]
        return
    fi
    if [ "$ntest" -eq 0 ]; then echo "$f: no tests found (no test_ functions and no main)"; return 0; fi
    while IFS="$tab" read -r name rc; do
        dots=$(printf '%.28s' "$name ............................")
        if [ "$rc" = 0 ]; then printf '  %s ok\n' "$dots"
        else printf '  %s FAILED (%s)\n' "$dots" "$(reason "$rc")"; fi
    done < "$out"
    if [ "$nfail" -eq 0 ]; then printf '%s: %s of %s tests passed\n' "$f" "$ntest" "$ntest"
    else printf '%s: %s of %s tests failed\n' "$f" "$nfail" "$ntest"; fi
    [ "$nfail" -eq 0 ]
}

# ---- coverage: plant one change at a time, require a test to catch it ----
mutate() { # KIND  (reads a line on stdin, prints the changed line or nothing)
    case "$1" in
        flip-lt) sed -E 's/([^<>=!]) *< *([^<=])/\1 >= \2/' ;;
        flip-gt) sed -E 's/([^<>=!]) *> *([^>=])/\1 <= \2/' ;;
        flip-eq) sed 's/==/!=/' ;;
        flip-ne) sed 's/!=/==/' ;;
        plus-minus) sed 's/ + / - /' ;;
        ret-zero) sed -E 's/(^|[^A-Za-z0-9_])ret ([^;]*[1-9][^;]*);/\1ret 0;/' ;;
    esac
}

coverage_run() { # FILE
    run_file "$file" "$tmpd/base"
    nfail=$(awk -F"$tab" '$1!="(none)" && $2!="0"' "$tmpd/base" | grep -c '')
    [ "$nfail" -eq 0 ] || { echo "frc test --coverage: the tests must all pass first" >&2; return 1; }
    # Lines that belong to a test_ function body are off limits; mutate only the covered code.
    awk 'BEGIN{d=0;intest=0}
        { op=gsub(/[{]/,"&"); cl=gsub(/[}]/,"&")
          if ($0 ~ /test_[A-Za-z0-9_]*[ \t]*\(/ && d==0) intest=1
          if (intest) print NR
          d=d+op-cl; if (intest && d<=0) intest=0 }' "$file" > "$tmpd/skip"
    n=$(grep -c '' "$file"); i=0; mutants=0; caught=0; : > "$tmpd/surv"
    while [ "$i" -lt "$n" ]; do
        i=$((i + 1))
        grep -qx "$i" "$tmpd/skip" && continue
        line=$(sed -n "${i}p" "$file")
        case "$line" in *//*) continue ;; esac
        for m in flip-lt flip-gt flip-eq flip-ne plus-minus ret-zero; do
            new=$(printf '%s\n' "$line" | mutate "$m")
            [ -n "$new" ] && [ "$new" != "$line" ] || continue
            awk -v ln="$i" -v repl="$new" 'NR==ln{print repl; next}{print}' "$file" > "$tmpd/mut.fahr"
            run_file "$tmpd/mut.fahr" "$tmpd/mres"
            mfail=$(awk -F"$tab" '$1!="(none)" && $2!="0"' "$tmpd/mres" | grep -c '')
            mutants=$((mutants + 1))
            if [ "$mfail" -gt 0 ]; then caught=$((caught + 1))
            else printf '  survived: line %s  %s  ->  %s\n' "$i" "$(echo "$line" | sed 's/^[ \t]*//')" "$(echo "$new" | sed 's/^[ \t]*//')" >> "$tmpd/surv"; fi
        done
    done
    cat "$tmpd/surv"
    if [ "$mutants" -eq 0 ]; then echo "coverage: no change could be planted in the code the tests cover"
    else printf 'coverage: the tests caught %s of %s planted changes\n' "$caught" "$mutants"; fi
    [ "$caught" -eq "$mutants" ]
}

# ---- drive ----
if [ -n "$file" ] && [ ! -d "$file" ]; then
    [ -f "$file" ] || { echo "frc test: no such file: $file" >&2; exit 2; }
    "$launcher" read "$file" >&2 || exit 1
    if [ -n "$coverage" ]; then coverage_run "$file"; exit $?; fi
    run_file "$file" "$tmpd/res"
    report_from "$file" "$tmpd/res"
    exit $?
fi

[ -n "$coverage" ] && { echo "frc test: --coverage takes one file" >&2; exit 2; }
top=${file:-.}
if [ -z "$file" ]; then
    d=$(pwd -P)
    while [ ! -f "$d/fahr.config" ] && [ "$d" != / ]; do d=$(dirname "$d"); done
    [ -f "$d/fahr.config" ] && top=$d
fi
# A test file is one matching *_test.fahr anywhere, or a .fahr under a tests/ folder that
# declares a test_ function. (A plain file under tests/, like own.fahr or prove_bad.fahr, is
# left out unless it is named *_test.fahr.)
find "${top%/}" -type d \( -name '.*' -o -name build \) -prune -o -type f \( -name '*_test.fahr' -o -path '*/tests/*.fahr' \) -print | LC_ALL=C sort -u > "$tmpd/cand"
: > "$tmpd/files"
while IFS= read -r f; do
    case "$f" in
        *_test.fahr) printf '%s\n' "$f" >> "$tmpd/files" ;;
        *) [ -n "$(discover "$f")" ] && printf '%s\n' "$f" >> "$tmpd/files" ;;
    esac
done < "$tmpd/cand"
[ -s "$tmpd/files" ] || { echo "frc test: no test files (*_test.fahr, or tests/*.fahr with a test_ function) under ${top%/}" >&2; exit 2; }
status=0
while IFS= read -r f; do
    "$launcher" read "$f" >&2 || { status=1; continue; }
    run_file "$f" "$tmpd/res"
    report_from "$f" "$tmpd/res" || status=1
done < "$tmpd/files"
exit $status
