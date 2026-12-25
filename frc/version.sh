#!/bin/sh
# frc version: the versions of frc, nanoFahr and microFahr, nanoFahr's backends with what is claimed of each, its modules, and the HOL4 and
# CakeML that frc finds. frc version --short, and frc --version, print only the first line.
#
#   version.sh FAHR [--short]
#
# Each repository's version is its VERSION file. Where its tag vVERSION is in its history, the number of commits since is added, as
# 0.1.0+3; then comes the commit, with -dirty where there are changes not committed. Where something is not found, its line says so, and
# the command still ends with 0.
fahr=$1 short=$2
esc=$(printf '\033')
if [ "${FRC_COLOR:-}" = always ] || { [ "${FRC_COLOR:-}" != never ] && [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; }; then
    paint() { printf '%s[%sm%s%s[0m' "$esc" "$1" "$2" "$esc"; }
else
    paint() { printf '%s' "$2"; }
fi
bold() { paint 1 "$1"; }
good() { paint 32 "$1"; }
warn() { paint 33 "$1"; }
dim() { paint 2 "$1"; }

# The version of the repository at $1: its VERSION, +N past its tag, and in brackets its commit, with -dirty, and $2 after it
version_of() {
    v=$(head -n 1 "$1/VERSION" 2>/dev/null)
    [ -n "$v" ] || v=$(warn "(no VERSION)")
    d=$(git -C "$1" describe --tags --match "v$v" --long --dirty --always 2>/dev/null)
    case $d in
        "") printf '%s' "$(bold "$v")"; [ -n "$2" ] && printf ' (%s)' "$2"; return ;;
        v"$v"-*) n=${d#v"$v"-}; n=${n%%-*}; [ "$n" != 0 ] && v="$v+$n"; d=${d#v"$v"-}; d=${d#*-g} ;;
    esac
    c=${d%-dirty}
    printf '%s (' "$(bold "$v")"
    [ -n "$3" ] && printf '%s ' "$3"
    printf '%s' "$c"
    [ "$c" != "$d" ] && printf '%s' "$(warn -dirty)"
    [ -n "$2" ] && printf ', %s' "$2"
    printf ')'
}

where() { (cd "$1" 2>/dev/null && pwd -P); }

date=$(git -C "$fahr" log -1 --format=%cd --date=short 2>/dev/null)
printf '%s %s\n' "$(bold frc)" "$(version_of "$fahr" "$date" Fahr)"
[ "$short" = --short ] && exit 0

# nanoFahr is in NANOFAHR, or next to this repository, as microFahr is. A checkout is known by its assembler's source, so that one from
# before VERSION and backends.txt is found too, and its line says what it lacks.
nano=$(where "${NANOFAHR:-$fahr/../nanoFahr}")
if [ -n "$nano" ] && [ -f "$nano/tools/nfas.c" ]; then
    printf '%s %s, in %s\n' "$(bold nanoFahr)" "$(version_of "$nano")" "$nano"
else
    if [ -n "${NANOFAHR:-}" ]; then m="not found: NANOFAHR is $NANOFAHR"; else m="not found next to this repository: set NANOFAHR to where it is"; fi
    printf '%s %s\n' "$(bold nanoFahr)" "$(warn "$m")"
    nano=
fi
tools=$(where "${MFAHR:-$fahr/../microFahr/build}")
if [ -n "$tools" ] && [ -x "$tools/mfrun" ]; then
    printf '%s %s, in %s: frc build runs on its mfrun\n' "$(bold microFahr)" "$(version_of "$tools/..")" "$tools"
else
    if [ -n "${MFAHR:-}" ]; then m="not found: MFAHR is $MFAHR"; else m="not found next to this repository: set MFAHR to its build folder, which frc build needs"; fi
    printf '%s %s\n' "$(bold microFahr)" "$(warn "$m")"
fi
echo

if [ -n "$nano" ] && [ -f "$nano/backends.txt" ]; then
    printf '%s\n' "$(bold "Backends            Tier                        Here")"
    while read -r kind name tier built label; do
        [ "$kind" = target ] || continue
        case $tier in
            proved) t=$(good "proved and tested") ;;
            proved-direct) t=$(good "proved, direct backend") ;;
            proved-cakeml) t=$(good "proved through CakeML") ;;
            tested) t=$(warn "tested, not proved") ;;
            cakeml-unbuilt) t=$(dim "CakeML backend, not built") ;;
            none) t=$(dim "no CakeML backend") ;;
            *) t=$tier ;;
        esac
        # The columns are padded by the plain text's length, as the colour codes take no room
        case $tier in proved) w=17 ;; proved-direct) w=22 ;; proved-cakeml) w=21 ;; tested) w=18 ;; cakeml-unbuilt) w=25 ;; none) w=17 ;; *) w=${#tier} ;; esac
        if [ "$built" = - ]; then h=$(dim -)
        elif [ -e "$nano/$built" ]; then h=$(good built)
        else h=$(dim "not built"); fi
        printf '  %-18s%s%*s%s\n' "$name" "$t" $((28 - w)) "" "$h"
    done < "$nano/backends.txt"
    modules=$(sed -n 's/^module //p' "$nano/backends.txt" | paste -s -d, - | sed 's/,/, /g')
    [ -n "$modules" ] && printf '%s%s, in every build\n' "$(bold "Modules             ")" "$modules"
elif [ -n "$nano" ]; then
    printf '%s%s\n' "$(bold "Backends            ")" "$(warn "not known: this nanoFahr has no backends.txt")"
else
    printf '%s%s\n' "$(bold "Backends            ")" "$(warn "not known: nanoFahr is not found")"
fi
echo

# A tool's version: the tag or commit of the folder it is in, where that is a git checkout. $3 is the variable that says where, $5 what
# needs it, and $4 what follows the folder.
tool() {
    if [ -z "$2" ]; then
        printf '%s%s\n' "$(bold "$1")" "$(warn "not set: $3$5")"
    elif [ ! -d "$2" ]; then
        printf '%s%s\n' "$(bold "$1")" "$(warn "not found: $3 is $2")"
    else
        t=$(git -C "$2" describe --tags --always --dirty 2>/dev/null)
        c=$(git -C "$2" rev-parse --short HEAD 2>/dev/null)
        if [ -z "$t" ]; then printf '%sin %s%s\n' "$(bold "$1")" "$2" "$4"
        elif [ "$t" = "$c" ]; then printf '%s%s, in %s%s\n' "$(bold "$1")" "$t" "$2" "$4"
        else printf '%s%s (%s), in %s%s\n' "$(bold "$1")" "$t" "$c" "$2" "$4"; fi
    fi
}
tool "HOL4                " "${HOLDIR:-}" HOLDIR ", for frc prove" ", which frc prove needs"
tool "CakeML              " "${CAKEMLDIR:-}" CAKEMLDIR "" ""
exit 0
