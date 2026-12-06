#!/bin/sh
# frc fix FILE [--write]: the frc launcher runs this as fix.sh FRC FILE WRITE PEDANTIC CONCISE.
#
# It checks FILE, and takes its first error. If reports.txt names a fix for it, fix.awk makes the change, and FILE is checked again: the change is
# kept only if that error is then gone from its place. It is shown, and written with --write, or if the answer to the question is yes.
here=$(dirname "$0")
frc=$1 file=$2 write=$3 pedantic=${4:+--pedantic} concise=${5:+--concise}
FRC_LOG=no
export FRC_LOG
dir=$(mktemp -d) || exit 2
trap 'rm -rf "$dir"' EXIT
"$frc" check --concise $pedantic "$file" > "$dir/before" 2>&1
first=$(LC_ALL=C awk -f "$here/token.awk" -f "$here/report.awk" -v form=fix -v table="$here/reports.txt" < "$dir/before")
if [ -z "$first" ]; then
    grep -q ': error: ' "$dir/before" && { cat "$dir/before" >&2; exit 2; }
    echo "frc fix: $file has no errors"
    exit 0
fi
tab=$(printf '\t')
IFS=$tab read -r action path row col text <<EOF
$first
EOF
error=$(grep -m 1 ': error: ' "$dir/before")
nofix() {
    FRC_LOG= "$frc" check $pedantic $concise "$file" >&2
    echo "frc fix: there is no fix for this here yet; the report says what you can do" >&2
    exit 1
}
[ -n "$action" ] && [ -f "$path" ] || nofix
LC_ALL=C awk -f "$here/token.awk" -f "$here/fix.awk" -v action="$action" -v row="$row" -v col="$col" -v text="$text" "$path" > "$dir/fixed" || nofix
# The change goes in for the check, and the file is put back unless it is kept.
cp "$path" "$dir/kept"
trap 'cp "$dir/kept" "$path"; rm -rf "$dir"' EXIT INT TERM
cat "$dir/fixed" > "$path"
"$frc" check --concise $pedantic "$file" > "$dir/after" 2>&1
if grep -qxF "$error" "$dir/after"; then
    cat "$dir/kept" > "$path"
    trap 'rm -rf "$dir"' EXIT
    nofix
fi
echo "frc fix: in $path, for line $row: $text"
diff -U0 "$dir/kept" "$path" | sed '1,2d; /^@@/d'
if [ -z "$write" ] && [ -t 0 ]; then
    printf 'Write it? [y/N] '
    read -r answer
    case $answer in y|Y|yes) write=1 ;; esac
fi
if [ -n "$write" ]; then
    trap 'rm -rf "$dir"' EXIT
    next=$(grep -m 1 ': error: ' "$dir/after")
    echo "frc fix: written.${next:+ The next error: $next}"
else
    echo "frc fix: not written: frc fix $file --write writes it"
fi
