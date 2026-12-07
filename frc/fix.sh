#!/bin/sh
# frc fix FILE [--write] [--pick N] [--all]. The frc launcher runs this as fix.sh FRC FILE WRITE PEDANTIC CONCISE PICK ALL.
#
# It checks FILE and takes its first error. reports.txt says what can be done about it: a fix, which keeps what the program means, or choices,
# of which the programmer picks one with --pick. fixes.awk makes the change, and FILE is checked again with it: a change is kept only if that
# error is then gone from its place, and there are no more errors in all than before. Where there are as many, the error that comes in its
# place is said. The change is shown, and written with --write, or if the answer to the question is yes. --all makes each
# fix in turn, until an error has none, and writes them.
#
# The file is never left half written: a change is tried in place, as the config around the file decides how it is read, and the file is put
# back after each try, and if anything stops the run.
here=$(dirname "$0")
frc=$1 file=$2 write=$3 pedantic=${4:+--pedantic} concise=${5:+--concise} pick=$6 all=$7
FRC_LOG=no FRC_WIDE=1
export FRC_LOG FRC_WIDE
us=$(printf '\037')
dir=$(mktemp -d) || exit 2
trap 'rm -rf "$dir"' EXIT
trap 'exit 130' INT TERM

say() { printf 'frc fix: %s\n' "$*"; }
complain() { printf 'frc fix: %s\n' "$*" >&2; }

# The first error, with what can be done about it, into $dir/first, and the error itself into $error. Gives 1 if there is no error.
first_error() {
    "$frc" check --concise $pedantic "$file" > "$dir/before" 2>&1 < /dev/null
    LC_ALL=C awk -f "$here/token.awk" -f "$here/fixes.awk" -f "$here/report.awk" -v form=fix -v table="$here/reports.txt" \
        -v grammar="$here/../docs/grammar.md" < "$dir/before" > "$dir/first"
    [ -s "$dir/first" ] || return 1
    IFS=$us read -r path row col text erow ecol < "$dir/first"
    error=$(grep -m 1 ': error: ' "$dir/before")
}

# The file with a change, into $dir/fixed. A file that has no newline at its end keeps none.
change() {
    LC_ALL=C awk -f "$here/token.awk" -f "$here/fixes.awk" -f "$here/fix.awk" -v action="$1" -v arg="$2" -v row="$row" -v col="$col" \
        -v erow="$erow" -v ecol="$ecol" -v text="$text" "$path" > "$dir/fixed" 2> /dev/null || return 1
    if [ -s "$path" ] && [ -n "$(tail -c 1 "$path")" ]; then
        n=$(wc -c < "$dir/fixed")
        head -c $((n - 1)) "$dir/fixed" > "$dir/fixed1" && mv "$dir/fixed1" "$dir/fixed"
    fi
    ! cmp -s "$path" "$dir/fixed"
}

# Whether the change in $dir/fixed takes the error away, and leaves no more errors in all than there were: it is put in place, the file is
# checked, and it is put back. What frc then says is in $dir/after.
works() {
    cp -p "$path" "$dir/kept" || return 1
    trap 'cat "$dir/kept" > "$path"; rm -rf "$dir"' EXIT
    cat "$dir/fixed" > "$path" || { cat "$dir/kept" > "$path"; return 1; }
    "$frc" check --concise $pedantic "$file" > "$dir/after" 2>&1 < /dev/null
    cat "$dir/kept" > "$path"
    trap 'rm -rf "$dir"' EXIT
    grep -qxF "$error" "$dir/after" && return 1
    [ "$(grep -c ': error: ' "$dir/after")" -le "$(grep -c ': error: ' "$dir/before")" ]
}

# Where a change leaves as many errors as there were, the one that comes in place of the error it took away.
then_says() {
    [ "$(grep -c ': error: ' "$dir/after")" -lt "$(grep -c ': error: ' "$dir/before")" ] && return
    grep ': error: ' "$dir/after" | grep -vxF -f "$dir/before" | head -n 1 | sed 's/^[^ ]*: error: / (frc then says: /; s/$/)/'
}

show_change() {
    diff "$path" "$dir/fixed" | sed -n 's/^< /  - /p; s/^> /  + /p'
}

# Writes $dir/fixed over the file, unless the file changed while frc fix ran.
write_it() {
    if ! cmp -s "$path" "$dir/kept"; then
        complain "$path changed while frc fix ran, so nothing was written"
        exit 1
    fi
    cat "$dir/fixed" > "$path" || { complain "cannot write $path"; exit 1; }
}

# Asks before writing, where nothing said to write and someone can answer.
asked() {
    [ -n "$write" ] && return 0
    [ -t 0 ] || return 1
    printf 'Write it? [y/N] '
    read -r answer
    case $answer in y|Y|yes|Yes) return 0 ;; esac
    return 1
}

report() {
    FRC_LOG= FRC_WIDE= "$frc" check $pedantic $concise "$file" >&2 < /dev/null
}

if ! first_error; then
    if grep -q ': error: ' "$dir/before"; then cat "$dir/before" >&2; exit 2; fi
    say "$file has no errors"
    exit 0
fi
if [ ! -f "$path" ]; then
    report
    complain "the error is in $path, which frc fix cannot open"
    exit 1
fi
if [ ! -w "$path" ]; then
    report
    complain "$path cannot be written, so frc fix cannot change it"
    exit 1
fi

if [ -n "$all" ]; then
    fixed=0
    while [ $fixed -lt 100 ]; do
        action=$(sed -n "s/^fix$us//p" "$dir/first" | cut -d "$us" -f 1)
        arg=$(sed -n "s/^fix$us//p" "$dir/first" | cut -d "$us" -f 2)
        [ -n "$action" ] && change "$action" "$arg" && works || break
        say "line $row of $path: $text"
        show_change
        write_it
        fixed=$((fixed + 1))
        first_error || { say "$fixed fixed, and $file has no errors now"; exit 0; }
    done
    say "$fixed fixed. What is left needs a choice or a hand:"
    report
    exit 1
fi

action=$(sed -n "s/^fix$us//p" "$dir/first" | cut -d "$us" -f 1)
arg=$(sed -n "s/^fix$us//p" "$dir/first" | cut -d "$us" -f 2)
if [ -n "$action" ] && [ -z "$pick" ]; then
    if ! change "$action" "$arg"; then
        report
        complain "there is no fix for this here yet; the report says what you can do"
        exit 1
    fi
    if ! works; then
        report
        complain "the fix for this did not take the error away here, so nothing was changed; the report says what you can do"
        exit 1
    fi
    say "line $row of $path: $text"
    show_change
    if asked; then
        write_it
        next=$(grep -m 1 ': error: ' "$dir/after")
        say "written.${next:+ The next error: $next}"
    else
        say "not written: frc fix $file --write writes it"
    fi
    exit 0
fi

# Choices: each is tried, and those that take the error away are offered.
grep "^choose$us" "$dir/first" > "$dir/choices"
if [ ! -s "$dir/choices" ]; then
    report
    complain "there is no fix for this here yet; the report says what you can do"
    exit 1
fi
if [ -n "$pick" ]; then
    line=$(sed -n "${pick}p" "$dir/choices")
    [ -n "$line" ] || { complain "there is no choice $pick: there are $(wc -l < "$dir/choices" | tr -d ' ')"; exit 2; }
    IFS=$us read -r _ action arg label <<EOF
$line
EOF
    if ! change "$action" "$arg" || ! works; then
        complain "choice $pick, to $label, does not take the error away here, so nothing was changed"
        exit 1
    fi
    say "line $row of $path: $text"
    say "$label:"
    show_change
    if asked; then
        write_it
        next=$(grep -m 1 ': error: ' "$dir/after")
        say "written.${next:+ The next error: $next}"
    else
        say "not written: frc fix $file --pick $pick --write writes it"
    fi
    exit 0
fi
say "line $row of $path: $text"
say "this needs a choice, which frc fix leaves to you. Pick one with frc fix $file --pick N:"
i=0 good=0
while IFS=$us read -r _ action arg label; do
    i=$((i + 1))
    if change "$action" "$arg" && works; then
        good=$((good + 1))
        echo "  $i. $label$(then_says)"
        show_change | sed 's/^/  /'
    else
        echo "  $i. $label (this does not take the error away here)"
    fi
done < "$dir/choices"
[ $good -gt 0 ] || { complain "none of them takes the error away here; the report says what you can do"; report; exit 1; }
exit 0
