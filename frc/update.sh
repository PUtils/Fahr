#!/bin/sh
# frc update: brings Fahr, nanoFahr and microFahr up to date with their origin, and builds again what that changed.
#
#   update.sh FAHR [--dry-run] [--no-build] [--only Fahr|nanoFahr|microFahr]
#
# Each repository is fetched, and moved on to its origin's default branch only by a fast-forward, only where it is on that branch, has no
# changes to tracked files and no commits of its own that origin lacks. Any other is left as it is, and its line says why: this never
# switches a branch, stashes, resets, rebases, merges or commits.
#
# What an update changed is built again: microFahr's mfc, mfrun and nfas when microFahr or nanoFahr moved, as they carry nanoFahr inside
# them, and only where nanoFahr is clean on its default branch; frc, when Fahr or mfc moved, or build/frc is not there. microFahr is built
# inside the opam switch nanofahr-vst where CompCert's ccomp is not on PATH. nanoFahr's own builds, and HOL4 and CakeML, are never touched.
# --only REPO updates one of the three, and builds what it changed. It ends with frc version, and ends with 1 if a fetch, a fast-forward or
# a build failed; a repository left as it is is no failure.
fahr=$(cd "$1" && pwd -P)
shift
dry= nobuild= only=
usage() { echo "usage: frc update [--dry-run] [--no-build] [--only Fahr|nanoFahr|microFahr]" >&2; exit 2; }
while [ $# -gt 0 ]; do
    case $1 in
        --dry-run) dry=1 ;;
        --no-build) nobuild=1 ;;
        --only) [ $# -ge 2 ] || usage; only=$2; shift ;;
        *) usage ;;
    esac
    shift
done
case $only in ""|Fahr|nanoFahr|microFahr) ;; *) usage ;; esac

esc=$(printf '\033')
if [ "${FRC_COLOR:-}" = always ] || { [ "${FRC_COLOR:-}" != never ] && [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; }; then
    paint() { printf '%s[%sm%s%s[0m' "$esc" "$1" "$2" "$esc"; }
else
    paint() { printf '%s' "$2"; }
fi
failed=0
# A line: the repository's name, what happened in colour, and why
say() {
    case $2 in
        updated|built|"would update"|"would build") c=32 ;;
        skipped) c=33 ;;
        failed) c=31; failed=1 ;;
        *) c=2 ;;
    esac
    printf '%s%*s%s %s\n' "$(paint 1 "$1")" $((12 - ${#1})) "" "$(paint "$c" "$2:")" "$3"
}
where() { (cd "$1" 2>/dev/null && pwd -P); }

nano=$(where "${NANOFAHR:-$fahr/../nanoFahr}")
[ -f "$nano/tools/nfas.c" ] || nano=
tools=$(where "${MFAHR:-$fahr/../microFahr/build}")
micro=
[ -n "$tools" ] && micro=$(where "$tools/..")
[ -n "$micro" ] && [ -f "$micro/host/mfrun.c" ] || micro=

# Where repository $1 stands: sets branch, default (as origin/main), and why, which is empty where it is clean on its default branch
stand() {
    default=$(git -C "$1" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
    [ -n "$default" ] || { git -C "$1" rev-parse -q --verify origin/main > /dev/null && default=origin/main; }
    branch=$(git -C "$1" symbolic-ref -q --short HEAD 2>/dev/null)
    why=
    if [ -z "$default" ]; then why="origin has no default branch here: git remote set-head origin --auto"
    elif [ -z "$branch" ]; then why="not on a branch (detached at $(git -C "$1" rev-parse --short HEAD))"
    elif [ "$branch" != "${default#origin/}" ]; then why="on $branch, not ${default#origin/}"
    else
        n=$(git -C "$1" status --porcelain --untracked-files=no | wc -l | tr -d ' ')
        [ "$n" = 0 ] || why="changes not committed in $n file$( [ "$n" = 1 ] || echo s)"
    fi
}

# Updates repository $2, named $1: sets moved where it moved on
moved_Fahr= moved_nanoFahr= moved_microFahr=
update() {
    name=$1 dir=$2
    [ -z "$only" ] || [ "$only" = "$name" ] || return 0
    if [ -z "$dir" ]; then say "$name" skipped "not found: frc version says where it looks"; return; fi
    if ! git -C "$dir" rev-parse --git-dir > /dev/null 2>&1; then say "$name" skipped "not a git checkout: $dir"; return; fi
    if ! out=$(git -C "$dir" fetch -q origin 2>&1); then say "$name" failed "could not fetch origin: $(printf '%s\n' "$out" | tail -n 1)"; return; fi
    stand "$dir"
    behind=0
    [ -n "$default" ] && behind=$(git -C "$dir" rev-list --count HEAD.."$default")
    if [ -n "$why" ]; then
        case $why in on*|"not on"*) [ "$behind" != 0 ] && why="$why; $default is $behind commit$( [ "$behind" = 1 ] || echo s) on. frc update changes only a clean ${default#origin/}" ;; esac
        say "$name" skipped "$why"
        return
    fi
    ahead=$(git -C "$dir" rev-list --count "$default"..HEAD)
    old=$(git -C "$dir" rev-parse --short HEAD)
    if [ "$behind" = 0 ]; then
        note=
        [ "$ahead" = 0 ] || note=", with $ahead commit$( [ "$ahead" = 1 ] || echo s) not pushed"
        say "$name" "up to date" "$branch at $old$note"
    elif [ "$ahead" != 0 ]; then
        say "$name" skipped "$branch has $ahead commit$( [ "$ahead" = 1 ] || echo s) of its own, and $default $behind new: merge or rebase it by hand"
    elif [ -n "$dry" ]; then
        say "$name" "would update" "$branch, $old..$(git -C "$dir" rev-parse --short "$default"), $behind commit$( [ "$behind" = 1 ] || echo s)"
        eval "moved_$name=1"
    elif out=$(git -C "$dir" merge -q --ff-only "$default" 2>&1); then
        say "$name" updated "$branch, $old..$(git -C "$dir" rev-parse --short HEAD), $behind commit$( [ "$behind" = 1 ] || echo s)"
        eval "moved_$name=1"
    else
        say "$name" failed "the fast-forward stopped, and $name is as it was: $(printf '%s\n' "$out" | head -n 1)"
    fi
}

update Fahr "$fahr"
update nanoFahr "$nano"
update microFahr "$micro"

# Runs a build, $3..., for $1, said as $2: its last lines where it fails
build() {
    name=$1 what=$2
    shift 2
    log=$(mktemp)
    start=$(date +%s)
    "$@" > "$log" 2>&1
    rc=$?
    t=$(( $(date +%s) - start ))
    if [ $rc = 0 ]; then
        rm -f "$log"
        return 0
    fi
    say "$name" failed "$what ended with $rc; the old build is kept. Its last lines:"
    tail -n 5 "$log" | sed 's/^/              /'
    rm -f "$log"
    return 1
}
took() { if [ "$t" -ge 60 ]; then printf '%dm %ds' $((t / 60)) $((t % 60)); else printf '%ds' "$t"; fi; }

if [ -z "$nobuild" ]; then
    echo
    mfc_moved=
    if [ -z "$micro" ]; then
        :
    elif [ -z "$moved_microFahr" ] && [ -z "$moved_nanoFahr" ]; then
        say microFahr "not built" "nothing it is made of changed"
    else
        stand "$nano"
        if [ -z "$nano" ]; then say microFahr "not built" "nanoFahr, which mfc and mfrun carry, is not found"
        elif [ -n "$why" ]; then say microFahr skipped "not built: nanoFahr is $why, and mfc and mfrun would take that in. Build it by hand with make"
        elif [ -n "$dry" ]; then say microFahr "would build" "build/mfc, build/mfrun and build/nfas"; mfc_moved=1
        else
            if command -v ccomp > /dev/null 2>&1; then set -- make -C "$micro" build/mfc build/mfrun build/nfas
            elif command -v opam > /dev/null 2>&1; then set -- opam exec --switch=nanofahr-vst -- make -C "$micro" build/mfc build/mfrun build/nfas
            else set -- ""; fi
            if [ -z "$1" ]; then say microFahr skipped "not built: CompCert's ccomp is not on PATH, and there is no opam for the nanofahr-vst switch"
            elif build microFahr make "$@"; then say microFahr built "build/mfc, build/mfrun and build/nfas, in $(took)"; mfc_moved=1; fi
        fi
    fi
    frc_out=$fahr/build/frc
    if [ -z "$moved_Fahr" ] && [ -z "$mfc_moved" ] && [ -x "$frc_out" ]; then
        say frc "not built" "nothing it is made of changed"
    elif [ -z "$tools" ] || [ ! -x "$tools/mfc" ]; then
        say frc skipped "not built: microFahr's mfc is not found"
    elif [ -n "$dry" ]; then
        say frc "would build" "build/frc with microFahr's mfc"
    else
        mkdir -p "$fahr/build"
        files=$(sed -n "s|^\([a-z_]*\.mfahr\)$|$fahr/frc/\1|p" "$fahr/frc/sources.txt")
        # Into a new file, which then takes the old one's place: a failed build keeps the old frc, and macOS does not stop a program
        # whose file is written over.
        # shellcheck disable=SC2086
        if build frc "tables.py --check" python3 "$fahr/frc/tables.py" --check && build frc mfc "$tools/mfc" $files -o "$frc_out.new"; then
            mv -f "$frc_out.new" "$frc_out"
            say frc built "build/frc from $(git -C "$fahr" rev-parse --short HEAD 2>/dev/null) with microFahr's mfc, in $(took)"
        else
            rm -f "$frc_out.new"
        fi
    fi
fi
echo
"$(dirname "$0")/version.sh" "$fahr"
exit $failed
