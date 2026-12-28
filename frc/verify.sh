#!/bin/sh
# frc verify [PKG]: re-fetch and re-check the project's dependencies (or just PKG) against what fahr.lock pins. The frc
# launcher runs this as verify.sh LAUNCHER HERE [PKG] [--json].
#
#   frc verify [PKG] [--json]
#
# For each dependency the project resolves, verify fetches it again and re-checks it against the lock: a registry
# library's bundle is re-hashed and compared with the src-digest fahr.lock pins (and its index signature re-checked,
# best-effort), a git library's pinned commit is checked out again, a folder library's folder is confirmed to be there.
# It reuses pkg.sh, so the report and a build never disagree. It needs a fahr.lock: there is nothing pinned to verify
# before the first build or `frc update`. It changes nothing. It exits 0 when every dependency verifies, 1 when one does
# not, and 2 on a usage or setup error. With --json it writes one object a dependency, on its own line.
#
# Not yet: the build-digest reproducibility check (re-build the dependency and compare, D2) waits for the publish side,
# which records a build-digest to compare against.
set -u
launcher=$1 here=$2
shift 2
exe=$here/../build/frc
[ -x "$exe" ] || { echo "frc verify: not built yet: run python3 tests/check_frc.py" >&2; exit 2; }

pkg= json=
while [ $# -gt 0 ]; do
    case $1 in
        --json) json=1 ;;
        -*) echo "frc verify: no such option: $1" >&2; exit 2 ;;
        *) [ -z "$pkg" ] || { echo "frc verify: one package at a time" >&2; exit 2; }; pkg=$1 ;;
    esac
    shift
done

# The project is the nearest fahr.config from here up.
d=$(pwd -P)
while [ ! -f "$d/fahr.config" ] && [ "$d" != / ]; do d=$(dirname "$d"); done
[ -f "$d/fahr.config" ] || { echo "frc verify: no fahr.config here or above; verify reads a project's dependencies" >&2; exit 2; }
root=$d config=$d/fahr.config
tab=$(printf '\t')

[ -f "$root/fahr.lock" ] || { echo "frc verify: no fahr.lock yet; there is nothing pinned to verify — run frc build or frc update first" >&2; exit 2; }

# The library table frc emits for the launcher: lib<TAB>NAME<TAB>SPEC<TAB>RESOLVE<TAB>SOURCE<TAB>ARG, one per dependency.
table=$({ printf 'options x.fahr\nfahr.config\n'; cat "$config"; } | "$exe" 2> /dev/null) || { echo "frc verify: cannot read $config" >&2; exit 2; }
libs=$(printf '%s\n' "$table" | grep "^lib$tab" || true)
if [ -z "$libs" ]; then
    [ -n "$json" ] || echo "frc verify: the project declares no dependencies"
    exit 0
fi

# What fahr.lock pins for a dependency, as a short label (a registry version, a git commit's first 7, or a folder path).
locked() { # NAME SOURCE
    awk -v n="$1" -v s="$2" '
        { line = $0; gsub(/[";]/, " ") }
        $1 == n && $2 == s {
            if (s == "registry") { for (i = 3; i <= NF; i++) if ($i == "version") { print $(i + 1); exit } }
            else if (s == "git") { for (i = 3; i <= NF; i++) if ($i == "commit") { print substr($(i + 1), 1, 7); exit } }
            else if (s == "folder") { for (i = 3; i <= NF; i++) if ($i == "folder") { print $(i + 1); exit } }
        }' "$root/fahr.lock"
}

jstr() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

found= rc=0
while IFS="$tab" read -r kind name spec resolve source arg; do
    [ "$kind" = lib ] || continue
    [ -z "$pkg" ] || [ "$pkg" = "$name" ] || continue
    [ -n "$found" ] || { [ -n "$json" ] || printf 'verifying against fahr.lock\n'; }
    found=1
    lock=$(locked "$name" "$source")
    # Re-resolve just this dependency, honouring the lock. pkg.sh re-hashes a registry blob and re-checks its signature,
    # re-checks out a git commit, confirms a folder. The lock is present, so pkg.sh never rewrites it.
    msg=$(FRC_IMPORTS="$name" "$here/pkg.sh" "$exe" "$config" "$root" 2>&1 > /dev/null)
    st=$?
    if [ $st -eq 0 ]; then
        result=ok detail=
        if [ "$source" = registry ]; then
            case $msg in *"signature not checked"*) sig=not-checked ;; *) sig=verified ;; esac
        else
            sig=-
        fi
    else
        result=failed detail=$(printf '%s' "$msg" | sed 's/^frc: //; 1!d') sig=-
        rc=1
    fi
    if [ -n "$json" ]; then
        printf '{"library":"%s","source":"%s","locked":"%s","result":"%s","signature":"%s","detail":"%s"}\n' \
            "$(jstr "$name")" "$source" "$(jstr "$lock")" "$result" "$sig" "$(jstr "$detail")"
    else
        label=$source; [ -n "$lock" ] && label="$source $lock"
        if [ "$result" = ok ]; then
            extra=
            [ "$source" = registry ] && extra=" (digest matches; signature $sig)"
            [ "$source" = git ] && extra=" (commit present)"
            [ "$source" = folder ] && extra=" (folder present)"
            printf '  %-16s %-26s ok%s\n' "$name" "$label" "$extra"
        else
            printf '  %-16s %-26s FAILED: %s\n' "$name" "$label" "$detail"
        fi
    fi
done <<EOF
$libs
EOF

if [ -n "$pkg" ] && [ -z "$found" ]; then
    echo "frc verify: the project has no dependency $pkg" >&2
    exit 2
fi
exit $rc
