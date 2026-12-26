#!/bin/sh
# frc fmt FILE [--write]. The frc launcher runs this as fmt.sh FRC FILE WRITE.
#
# It writes FILE the one canonical way, changing only the space between tokens, never the tokens, so the program means what it did.
# fmt.awk does the work and checks its own output holds the very same tokens; if a file ever broke that, nothing is written.
#
#   frc fmt FILE            shows the change, and offers to write it where someone can answer; says nothing and ends with 0 when FILE is already formatted
#   frc fmt FILE --write    writes it in place
#
# Without --write, the end status is 1 when FILE is not formatted and 0 when it is, so `frc fmt FILE` is a check for a script or CI.
here=$(dirname "$0")
frc=$1 file=$2 write=$3

complain() { printf 'frc fmt: %s\n' "$*" >&2; }

dir=$(mktemp -d) || exit 2
trap 'rm -rf "$dir"' EXIT
trap 'exit 130' INT TERM

LC_ALL=C awk -f "$here/fmt.awk" "$file" > "$dir/fmt" 2> "$dir/err"
st=$?
if [ "$st" -ne 0 ]; then
    case $st in
        3) complain "formatting $file would change what it means, so nothing was written; this is a bug in frc fmt — please report it" ;;
        *) complain "cannot format $file"; [ -s "$dir/err" ] && cat "$dir/err" >&2 ;;
    esac
    exit 2
fi

if cmp -s "$file" "$dir/fmt"; then
    exit 0
fi

# FILE is not formatted.
write_it() {
    if [ ! -w "$file" ]; then complain "$file cannot be written"; exit 2; fi
    cat "$dir/fmt" > "$file" || { complain "cannot write $file"; exit 2; }
}

if [ -n "$write" ]; then
    write_it
    printf 'frc fmt: wrote %s\n' "$file"
    exit 0
fi

# Show the change.
diff "$file" "$dir/fmt" | sed -n 's/^< /  - /p; s/^> /  + /p'

# Offer to write it where someone can answer; otherwise end with 1 so a script sees that FILE is not formatted.
if [ -t 0 ] && [ -t 1 ]; then
    printf 'frc fmt: %s is not formatted. Write it? [y/N] ' "$file"
    read -r answer
    case $answer in
        y|Y|yes|Yes) write_it; printf 'frc fmt: wrote %s\n' "$file"; exit 0 ;;
    esac
fi
complain "$file is not formatted: frc fmt $file --write writes it"
exit 1
