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
#   registry from the registry FRC_REGISTRY names (a local folder so far): the library's index file picks a version, its
#            bundle is fetched by src-digest, the sha256 is checked (always) and the index signature is checked
#            (best-effort, ssh-keygen -Y), the bundle is unpacked into ROOT/build/pkg/<name>-<version>, and the src-digest
#            is pinned in fahr.lock. Without FRC_REGISTRY a registry library is an error naming it.
#
# fahr.lock is in fahr.config's own style. frc writes it; it is not edited by hand:
#   lock {
#       geometry folder "../geo";
#       http git "https://example.com/http" commit "<40-hex>";
#       codec registry version "1.4.2" src-digest "sha256:<64-hex>";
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

# The sha256 of a file, hex, with whatever the machine has.
sha256_of() { # FILE -> hex
    if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1" | cut -d ' ' -f 1
    elif command -v shasum > /dev/null 2>&1; then shasum -a 256 "$1" | cut -d ' ' -f 1
    else openssl dgst -sha256 "$1" | sed 's/.* //'; fi
}

# The src-digest fahr.lock pins for a registry library, if any.
reg_pinned() { # NAME -> algo:hex, or nothing
    [ -f "$lock" ] || return 0
    awk -v n="$1" '
        { gsub(/[";]/, " ") }
        $1 == n && $2 == "registry" { for (i = 3; i <= NF; i++) if ($i == "src-digest") { print $(i + 1); exit } }' "$lock"
}

# From an index file (one "version algo:digest blob-path" line per version), the line a spec picks: an exact version, the
# newest or earliest for latest/first/*, or the newest within the same major for a ^range. Prints the whole line, or nothing.
pick_version() { # INDEXFILE SPEC
    awk -v spec="$2" '
        function norm(v,  a) { split(v, a, "."); return sprintf("%010d.%010d.%010d", a[1] + 0, a[2] + 0, a[3] + 0) }
        { line[NR] = $0; ver[NR] = $1 }
        END {
            if (spec == "latest" || spec == "*") mode = "hi"
            else if (spec == "first") mode = "lo"
            else if (substr(spec, 1, 1) == "^") { mode = "hi"; base = norm(substr(spec, 2)); split(substr(spec, 2), bb, "."); bmaj = bb[1] + 0 }
            else { for (i = 1; i <= NR; i++) if (ver[i] == spec) { print line[i]; exit } ; exit }
            best = ""
            for (i = 1; i <= NR; i++) {
                k = norm(ver[i])
                if (mode == "hi" && base != "") { split(ver[i], vv, "."); if (vv[1] + 0 != bmaj || k < base) continue }
                if (best == "" || (mode == "lo" ? k < bestk : k > bestk)) { best = line[i]; bestk = k }
            }
            if (best != "") print best
        }' "$1"
}

# Best-effort signature check: the registry signs each package's index file with ssh-keygen -Y; the signature is checked
# against the registry's allowed_signers and the principal in root.txt. A signature that is present and does not verify is a
# hard error (a tamper signal); a missing tool, key or signature only warns, because the sha256 digest is the root of trust.
check_sig() { # REG INDEXFILE NAME
    _sig=$2.sig _signers=$1/allowed_signers
    _principal=$(awk '$1 == "principal" { print $2; exit }' "$1/root.txt" 2> /dev/null)
    if ! command -v ssh-keygen > /dev/null 2>&1; then
        echo "frc: library $3: signature not checked (no ssh-keygen); trusting the sha256 digest" >&2; return 0
    fi
    if [ ! -f "$_sig" ] || [ ! -f "$_signers" ] || [ -z "$_principal" ]; then
        echo "frc: library $3: signature not checked (the registry gives none for it); trusting the sha256 digest" >&2; return 0
    fi
    ssh-keygen -Y verify -f "$_signers" -I "$_principal" -n fahr-registry -s "$_sig" < "$2" > /dev/null 2>&1 \
        || die "library $3: the registry's index signature for $3 does not verify — the registry may be tampered"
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
            reg=${FRC_REGISTRY:-}
            [ -n "$reg" ] || die "library $name: no registry configured; set FRC_REGISTRY, or give $name a git or folder source in fahr.config"
            case $reg in file://*) reg=${reg#file://} ;; esac
            [ -d "$reg" ] || die "library $name: the registry $reg is not a folder (only a local registry is supported so far; use a git or folder source otherwise)"
            shard=$(printf '%s' "$name" | cut -c 1-2)
            idx=$reg/index/$shard/$name
            [ -f "$idx" ] || die "library $name: the registry has no library $name"
            # The version: the lock's src-digest (honoured unless update), else what the spec picks.
            wdigest=
            [ -z "$update" ] && wdigest=$(reg_pinned "$name")
            if [ -n "$wdigest" ]; then
                line=$(awk -v d="$wdigest" '$2 == d { print; exit }' "$idx")
                [ -n "$line" ] || die "library $name: fahr.lock pins $wdigest, which the registry's index for $name does not list"
            else
                line=$(pick_version "$idx" "$spec")
                [ -n "$line" ] || die "library $name: the registry has no version of $name matching $spec"
            fi
            oldifs=$IFS; IFS=' '; set -- $line; IFS=$oldifs
            ver=$1 digest=$2 blobrel=$3
            case $digest in sha256:?*) ;; *) die "library $name: the registry lists $ver with a digest that is not sha256 ($digest)" ;; esac
            blob=$reg/$blobrel
            [ -f "$blob" ] || die "library $name: the registry has no blob $blobrel for $name $ver"
            got=sha256:$(sha256_of "$blob")
            [ "$got" = "$digest" ] || die "library $name: $name $ver does not match its digest (index has $digest, the blob is $got) — the registry may be tampered"
            check_sig "$reg" "$idx" "$name"
            # Unpack the bundle into the cache once; the search points at it. It must carry the library's interface.
            dir=$cache/$name-$ver
            if [ ! -f "$dir/$name.ifahr" ]; then
                rm -rf "$dir"; mkdir -p "$dir" || die "library $name: cannot make the package cache $dir"
                tar -xf "$blob" -C "$dir" 2> /dev/null || die "library $name: cannot unpack $blobrel for $name $ver"
            fi
            [ -f "$dir/$name.ifahr" ] || die "library $name: $name $ver has no $name.ifahr in its bundle"
            roots=$roots$dir'
'
            newlock=$newlock"    $name registry version \"$ver\" src-digest \"$digest\";
"
            ;;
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
