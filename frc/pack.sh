#!/bin/sh
# frc pack NAME VERSION: bundle this library and add it to a local registry. The frc launcher runs this as
# pack.sh LAUNCHER HERE NAME VERSION [--registry DIR] [--key PATH] [--force] [--json].
#
#   frc pack NAME VERSION [--registry DIR] [--key PATH] [--force] [--json]
#
# NAME and VERSION are the library's name and version (X.Y.Z). What the bundle holds is the project's `publish` statement
# in fahr.config: `publish sources;` ships every .fahr and .ifahr under the project (minus build/, fahr.lock and .git), and
# `publish file { "..."; ... }` ships exactly the files listed. The bundle must carry NAME.ifahr, the library's interface, at
# its root, since that is what a consumer resolves.
#
# pack writes into the registry DIR gives, or $FRC_REGISTRY: it tars the files, takes the tar's sha256, stores it at
# blobs/<ab>/<digest>.tar, and adds the line "VERSION sha256:<digest> <blob>" to index/<ab>/NAME. A version is immutable:
# packing the same bytes again is a no-op, and a different digest for a version already published is refused unless --force.
# With a signing key (--key, else $FRC_SIGN_KEY) it signs the index with ssh-keygen -Y (namespace fahr-registry); without one
# it writes the entry unsigned. pack never pushes: it leaves the registry folder changed for you to review and push.
#
# It exits 0 on success (an identical re-pack included), 2 on a usage or setup error, 1 on a write or signing failure.
#
# Not yet: a reproducible-bundle digest across machines (D2) — the tar is not metadata-normalised, so a re-pack elsewhere can
# differ and need --force. The digest pack records is still the one a consumer checks against.
set -u
die() { echo "frc pack: $1" >&2; exit "${2:-1}"; }

launcher=$1 here=$2
shift 2
exe=$here/../build/frc
[ -x "$exe" ] || die "not built yet: run python3 tests/check_frc.py" 2

name= version= reg=${FRC_REGISTRY:-} key=${FRC_SIGN_KEY:-} force= json=
while [ $# -gt 0 ]; do
    case $1 in
        --registry) [ $# -ge 2 ] || die "--registry needs a folder" 2; reg=$2; shift ;;
        --key) [ $# -ge 2 ] || die "--key needs a path" 2; key=$2; shift ;;
        --force) force=1 ;;
        --json) json=1 ;;
        -*) die "no such option: $1" 2 ;;
        *)
            if [ -z "$name" ]; then name=$1
            elif [ -z "$version" ]; then version=$1
            else die "too many arguments; usage: frc pack NAME VERSION [--registry DIR] [--key PATH] [--force] [--json]" 2
            fi ;;
    esac
    shift
done

[ -n "$name" ] || die "usage: frc pack NAME VERSION [--registry DIR] [--key PATH] [--force] [--json]" 2
[ -n "$version" ] || die "a version is needed, like 1.4.2" 2
case $name in *[!A-Za-z0-9_-]*|'') die "a library name is letters, digits, _ or -" 2 ;; esac
case $version in *[!0-9.]*|.*|*.|'') die "a version is digits and dots, like 1.4.2" 2 ;; esac

[ -n "$reg" ] || die "no registry: pass --registry DIR or set FRC_REGISTRY" 2
case $reg in file://*) reg=${reg#file://} ;; esac
[ -d "$reg" ] || die "the registry $reg is not a folder (create it, or point --registry/FRC_REGISTRY at one)" 2

# The project is the nearest fahr.config from here up.
d=$(pwd -P)
while [ ! -f "$d/fahr.config" ] && [ "$d" != / ]; do d=$(dirname "$d"); done
[ -f "$d/fahr.config" ] || die "no fahr.config here or above; pack reads a project's publish statement" 2
root=$d config=$d/fahr.config
tab=$(printf '\t')

# The publish statement, as frc states it: publish<TAB>sources, or publish<TAB>file<TAB>PATH<TAB>...
table=$({ printf 'options x.fahr\nfahr.config\n'; cat "$config"; } | "$exe" 2> /dev/null) || die "cannot read $config" 2
pub=$(printf '%s\n' "$table" | grep "^publish$tab" || true)
[ -n "$pub" ] || die "fahr.config has no publish statement; add 'publish sources;' or a 'publish file { ... }' block to say what ships" 2

mode=$(printf '%s' "$pub" | cut -f2)
if [ "$mode" = sources ]; then
    files=$(cd "$root" && find . \( -path './build' -o -path './build/*' -o -path './.git' -o -path './.git/*' \) -prune \
        -o -type f \( -name '*.fahr' -o -name '*.ifahr' \) -print | sed 's|^\./||' | sort)
    [ -n "$files" ] || die "publish sources found no .fahr or .ifahr under $root" 2
else
    files=$(printf '%s' "$pub" | cut -f3- | tr "$tab" '\n' | sed '/^$/d' | sort -u)
    [ -n "$files" ] || die "the publish file list is empty; name the files that ship, or use 'publish sources;'" 2
    # Every listed file must be there.
    printf '%s\n' "$files" | while IFS= read -r f; do
        [ -f "$root/$f" ] || die "publish lists $f, which is not under $root"
    done || exit 1
fi

# The bundle must carry the interface at its root.
printf '%s\n' "$files" | grep -qx "$name.ifahr" \
    || die "the publish list must include $name.ifahr (the library's interface) at the project root" 2

tmp=$(mktemp -d) || die "cannot make a temporary folder"
trap 'rm -rf "$tmp"' EXIT INT TERM
printf '%s\n' "$files" > "$tmp/list"
tar -cf "$tmp/bundle.tar" -C "$root" -T "$tmp/list" 2> /dev/null || die "cannot bundle the library's files"

sha256_of() { # FILE -> hex
    if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1" | cut -d ' ' -f 1
    elif command -v shasum > /dev/null 2>&1; then shasum -a 256 "$1" | cut -d ' ' -f 1
    else openssl dgst -sha256 "$1" | sed 's/.* //'; fi
}
hex=$(sha256_of "$tmp/bundle.tar")
[ -n "$hex" ] || die "cannot take the bundle's sha256"
digest=sha256:$hex
ab=$(printf '%s' "$hex" | cut -c 1-2)
blobrel=blobs/$ab/$hex.tar
sh=$(printf '%s' "$name" | cut -c 1-2)
idx=$reg/index/$sh/$name

# Immutability: a version already published may not change its bytes without --force; identical is a no-op.
state=new
if [ -f "$idx" ]; then
    existing=$(awk -v v="$version" '$1 == v { print $2; exit }' "$idx")
    if [ -n "$existing" ]; then
        if [ "$existing" = "$digest" ]; then state=same
        elif [ -z "$force" ]; then
            die "version $version of $name is already published with a different digest ($existing); pass --force to replace it" 2
        else state=replace
        fi
    fi
fi

# A change to a signed index must be re-signed, or its signature goes stale and every consumer reads the registry as
# tampered. If the index is signed and no key is given to re-sign it, refuse before writing anything.
if [ "$state" != same ] && [ -f "$idx.sig" ] && [ -z "$key" ]; then
    die "the registry's index for $name is signed; pass --key PATH to re-sign it after this change (an unsigned change would leave a stale signature and break every consumer)" 2
fi

# Write the blob, then the index line. The blob is content-addressed, so writing it again is harmless.
mkdir -p "$reg/blobs/$ab" || die "cannot write to the registry's blobs folder"
cp "$tmp/bundle.tar" "$reg/$blobrel" || die "cannot write the bundle to $blobrel"
mkdir -p "$reg/index/$sh" || die "cannot write to the registry's index folder"
line="$version $digest $blobrel"
if [ "$state" = same ]; then
    : # the line is already there, unchanged
elif [ "$state" = replace ]; then
    tmpidx=$tmp/idx
    awk -v v="$version" '$1 != v' "$idx" > "$tmpidx" && printf '%s\n' "$line" >> "$tmpidx" && mv "$tmpidx" "$idx" \
        || die "cannot rewrite the index $idx"
else
    printf '%s\n' "$line" >> "$idx" || die "cannot write the index $idx"
fi

# Sign the index, if a key is given. frc never makes a key; allowed_signers and root.txt are the registry's to set.
signed=false
if [ -n "$key" ]; then
    command -v ssh-keygen > /dev/null 2>&1 || die "--key given but ssh-keygen is not installed"
    [ -f "$key" ] || die "the signing key $key is not there" 2
    # ssh-keygen -Y sign will not overwrite an existing signature, so clear it first; otherwise a re-signed index keeps its
    # stale .sig and every consumer reads the registry as tampered.
    rm -f "$idx.sig"
    ssh-keygen -Y sign -f "$key" -n fahr-registry "$idx" < /dev/null > /dev/null 2>&1 \
        || die "signing failed; is $key an SSH private key?"
    signed=true
fi

if [ -n "$json" ]; then
    jstr() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
    printf '{"library":"%s","version":"%s","digest":"%s","blob":"%s","signed":%s,"registry":"%s","state":"%s"}\n' \
        "$(jstr "$name")" "$(jstr "$version")" "$digest" "$(jstr "$blobrel")" "$signed" "$(jstr "$reg")" "$state"
else
    case $state in
        same)    echo "$name $version is already in the registry with this digest; nothing to do." ;;
        replace) echo "Replaced $name $version in the registry." ;;
        new)     echo "Added $name $version to the registry." ;;
    esac
    echo "  digest  $digest"
    echo "  bundle  $blobrel ($(printf '%s' "$files" | grep -c . ) files)"
    if [ "$signed" = true ]; then echo "  signed  index/$sh/$name.sig"
    else echo "  signed  no (no --key or \$FRC_SIGN_KEY; the sha256 digest still stands)"; fi
    echo "Wrote into $reg. Review the change and push the registry to publish it."
fi
