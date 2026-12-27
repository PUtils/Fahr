#!/bin/sh
# frc package resolution. The frc launcher runs this to turn fahr.config's libs block into module search roots, and to keep
# fahr.lock. frc itself only reads and checks fahr.config; resolving a library, fetching it and the lock file are here, next to
# project.sh, as finding and linking an .ifahr already is the launcher's.
#
#   pkg.sh FRC CONFIG ROOT [update]
#
# FRC is the built frc, CONFIG the path to fahr.config, ROOT the folder it is in (absolute). It prints, to stdout, one resolved
# module root per line, in the order the libraries are listed, for the launcher to search for a .ifahr. A resolution error goes to
# stderr and the command exits 1. With update, fahr.lock is rewritten from what resolves now; without it, an existing fahr.lock is
# honoured (a git library is checked out at the commit it pins), and the lock is written only when there is none yet.
#
# Resolution is lazy: only a library the program imports is resolved and fetched. The launcher passes the imported top-level
# names in FRC_IMPORTS (space-separated); a declared but unimported library is checked by the config parser but left alone, so
# a project that imports none builds as though the block were absent. FRC_PKG_ALL=1 resolves the whole declared set instead,
# for the whole-set lock (frc update).
#
# A library's source decides how it resolves:
#   folder   its folder, taken relative to ROOT; it must hold NAME.ifahr, the library's interface
#   git      cloned into ROOT/build/pkg/<key> and checked out: at the commit fahr.lock pins, else at the tag of an exact version
#            (vX.Y.Z then X.Y.Z), else at the default branch's head; the commit is pinned in fahr.lock
#   registry refused for now, with a note to use a git or folder source until there is a registry
#
# fahr.lock is in fahr.config's own style. frc writes it; it is not edited by hand:
#   lock {
#       geometry folder "../geo";
#       http git "https://example.com/http" commit "<40-hex>";
#   }
set -u
frc=$1 config=$2 root=$3 update=${4:-}
tab=$(printf '\t')
lock=$root/fahr.lock
cache=$root/build/pkg
# Resolution is lazy: the launcher passes the program's imported top-level names in FRC_IMPORTS (space-separated), and
# only a library among them is resolved and fetched. A declared but unimported library is left alone. FRC_PKG_ALL=1
# resolves the whole declared set regardless, for the whole-set lock (frc update).
imports=" ${FRC_IMPORTS:-} "
all=${FRC_PKG_ALL:-}

die() { echo "frc: $1" >&2; exit 1; }

# The library table frc emits for the launcher: lib<TAB>NAME<TAB>SPEC<TAB>RESOLVE<TAB>SOURCE<TAB>ARG, one per dependency.
table=$({ printf 'options x.fahr\nfahr.config\n'; cat "$config"; } | "$frc" 2> /dev/null) || die "cannot read $config"
libs=$(printf '%s\n' "$table" | grep "^lib$tab" || true)
[ -n "$libs" ] || exit 0

# The commit fahr.lock pins for a git library, if any.
pinned() { # NAME -> commit, or nothing
    [ -f "$lock" ] || return 0
    awk -v n="$1" '
        { gsub(/[";]/, " ") }
        $1 == n && $2 == "git" { for (i = 3; i <= NF; i++) if ($i == "commit") { print $(i + 1); exit } }' "$lock"
}

# A stable, readable name for a git url's cache folder: its last path part, and a hash so two urls never collide.
key_for() { # URL
    base=$(printf '%s' "$1" | sed 's![/.]*$!!; s!.*/!!; s!\.git$!!; s![^A-Za-z0-9_-]!_!g')
    h=$(printf '%s' "$1" | cksum | cut -d ' ' -f 1)
    printf '%s-%s' "${base:-lib}" "$h"
}

roots= newlock=
while IFS="$tab" read -r kind name spec resolve source arg; do
    [ "$kind" = lib ] || continue
    # Lazy: skip a library the program does not import, unless the whole set is asked for.
    if [ -z "$all" ]; then
        case $imports in *" $name "*) ;; *) continue ;; esac
    fi
    case $source in
        folder)
            case $arg in /*) dir=$arg ;; *) dir=$root/$arg ;; esac
            dir=$(cd "$dir" 2> /dev/null && pwd -P) || die "library $name: its folder $arg is not there (from $root)"
            [ -f "$dir/$name.ifahr" ] || die "library $name: $dir has no $name.ifahr, the interface a folder library must provide"
            roots=$roots$dir'
'
            newlock=$newlock"    $name folder \"$arg\";
"
            ;;
        git)
            k=$(key_for "$arg")
            dir=$cache/$k
            if [ ! -d "$dir/.git" ]; then
                mkdir -p "$cache" || die "library $name: cannot make the package cache $cache"
                git clone --quiet "$arg" "$dir" 2> /dev/null || die "library $name: cannot clone $arg"
            fi
            commit=
            [ -z "$update" ] && commit=$(pinned "$name")
            if [ -n "$commit" ]; then
                git -C "$dir" checkout --quiet --detach "$commit" 2> /dev/null || {
                    git -C "$dir" fetch --quiet --tags origin 2> /dev/null
                    git -C "$dir" checkout --quiet --detach "$commit" 2> /dev/null || die "library $name: fahr.lock pins commit $commit, which $arg does not have"
                }
            else
                git -C "$dir" fetch --quiet --tags origin 2> /dev/null
                ref=
                case $spec in
                    [0-9]*)
                        if git -C "$dir" rev-parse -q --verify "refs/tags/v$spec^{commit}" > /dev/null 2>&1; then ref=v$spec
                        elif git -C "$dir" rev-parse -q --verify "refs/tags/$spec^{commit}" > /dev/null 2>&1; then ref=$spec
                        else die "library $name: $arg has no tag v$spec or $spec for version $spec"; fi ;;
                    *)
                        git -C "$dir" remote set-head --auto origin > /dev/null 2>&1
                        if git -C "$dir" rev-parse -q --verify origin/HEAD > /dev/null 2>&1; then ref=origin/HEAD
                        elif git -C "$dir" rev-parse -q --verify origin/main > /dev/null 2>&1; then ref=origin/main
                        elif git -C "$dir" rev-parse -q --verify origin/master > /dev/null 2>&1; then ref=origin/master
                        else die "library $name: cannot find the default branch of $arg"; fi ;;
                esac
                git -C "$dir" checkout --quiet --detach "$ref" 2> /dev/null || die "library $name: cannot check out $ref of $arg"
                commit=$(git -C "$dir" rev-parse HEAD 2> /dev/null) || die "library $name: cannot read the commit of $arg"
            fi
            [ -f "$dir/$name.ifahr" ] || die "library $name: $arg has no $name.ifahr at $commit"
            roots=$roots$dir'
'
            newlock=$newlock"    $name git \"$arg\" commit \"$commit\";
"
            ;;
        registry)
            die "library $name: there is no registry yet; give it a git or folder source in fahr.config" ;;
        *)
            die "library $name: unknown source $source" ;;
    esac
done <<EOF
$libs
EOF

# The lock is written when there is none yet, or when update is asked for.
if [ -n "$update" ] || [ ! -f "$lock" ]; then
    {
        printf '// fahr.lock — written by frc from fahr.config. Do not edit by hand; run frc to refresh it.\n'
        printf 'lock {\n'
        printf '%s' "$newlock"
        printf '}\n'
    } > "$lock.tmp" && mv "$lock.tmp" "$lock"
fi

printf '%s' "$roots"
