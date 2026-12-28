#!/bin/sh
# frc trust [PKG]: a report of the project's dependencies (or just PKG) — each one's version and source, how far it is
# trusted, and the capabilities it asks for. The frc launcher runs this as trust.sh LAUNCHER HERE [PKG] [--json].
#
#   frc trust [PKG] [--json]
#
# For each dependency trust prints its source and version, its trust tier, and the host capabilities it reaches:
#   checked         pure Fahr source, checked against its interface (the usual tier for a Fahr library)
#   trusted-native  a native package: unprovable code behind a capability, run in its own process
#   proved          ships a certificate the consumer re-checked (proof-carrying packages, later)
# A dependency's capability demand is read the way the launcher's own gate reads a program's: the dependency is compiled
# (frc asm) and the host calls it emits are collected, so a capability a library uses privately — not shown in its
# interface — still appears. The interface's own host declarations are folded in too. Each capability is shown by its
# number, with a name where the number is a known one. trust changes nothing and resolves offline where the lock and
# cache already have what it needs. With --json it writes one object a dependency, on its own line.
#
# Not yet: proved / trusted-native are reported where a certificate or a native package is found; neither format exists
# before the publish side and proof-carrying packages, so a Fahr-source dependency reports `checked`.
set -u
launcher=$1 here=$2
shift 2
exe=$here/../build/frc
[ -x "$exe" ] || { echo "frc trust: not built yet: run python3 tests/check_frc.py" >&2; exit 2; }

pkg= json=
while [ $# -gt 0 ]; do
    case $1 in
        --json) json=1 ;;
        -*) echo "frc trust: no such option: $1" >&2; exit 2 ;;
        *) [ -z "$pkg" ] || { echo "frc trust: one package at a time" >&2; exit 2; }; pkg=$1 ;;
    esac
    shift
done

d=$(pwd -P)
while [ ! -f "$d/fahr.config" ] && [ "$d" != / ]; do d=$(dirname "$d"); done
[ -f "$d/fahr.config" ] || { echo "frc trust: no fahr.config here or above; trust reads a project's dependencies" >&2; exit 2; }
root=$d config=$d/fahr.config
tab=$(printf '\t')

table=$({ printf 'options x.fahr\nfahr.config\n'; cat "$config"; } | "$exe" 2> /dev/null) || { echo "frc trust: cannot read $config" >&2; exit 2; }
libs=$(printf '%s\n' "$table" | grep "^lib$tab" || true)
if [ -z "$libs" ]; then
    [ -n "$json" ] || echo "frc trust: the project declares no dependencies"
    exit 0
fi

# trust changes nothing: if there is no lock yet, remove the one resolution writes.
had_lock=0; [ -f "$root/fahr.lock" ] && had_lock=1

# What the lock pins for a dependency, as a version or a commit's first 7.
locked() { # NAME SOURCE
    [ -f "$root/fahr.lock" ] || return 0
    awk -v n="$1" -v s="$2" '
        { gsub(/[";]/, " ") }
        $1 == n && $2 == s {
            if (s == "registry") { for (i = 3; i <= NF; i++) if ($i == "version") { print $(i + 1); exit } }
            else if (s == "git") { for (i = 3; i <= NF; i++) if ($i == "commit") { print substr($(i + 1), 1, 7); exit } }
        }' "$root/fahr.lock"
}

# A known capability's name; nothing for a number we do not name, so the report shows just the number then.
capname() { # N
    case $1 in
        1) echo print ;; 2) echo scan ;; 3|4|5) echo window ;;
        6) echo entropy ;; 7) echo clock-monotonic ;; 8) echo clock-wall ;;
        9) echo args ;; 10) echo files ;; 11) echo net-tcp ;; 12) echo net-udp ;;
        *) echo "" ;;
    esac
}

jstr() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

found=
while IFS="$tab" read -r kind name spec resolve source arg; do
    [ "$kind" = lib ] || continue
    [ -z "$pkg" ] || [ "$pkg" = "$name" ] || continue
    [ -n "$found" ] || { [ -n "$json" ] || printf '%-16s %-26s %-14s %s\n' dependency source tier capabilities; }
    found=1

    dir=$(FRC_IMPORTS="$name" "$here/pkg.sh" "$exe" "$config" "$root" 2> /dev/null | sed '/^$/d' | tail -1)
    # The capability demand: what the compiled implementation emits (private uses included), folded with what the
    # interface declares. If there is no source to compile, or it will not compile here, fall back to the interface.
    caps= capsource=declared
    if [ -n "$dir" ] && [ -f "$dir/$name.fahr" ] && asm=$("$launcher" asm "$dir/$name.fahr" 2> /dev/null); then
        caps=$(printf '%s\n' "$asm" | sed -n 's/^    host\(io\)\{0,1\} //p')
        capsource=compiled
    fi
    if [ -n "$dir" ] && [ -f "$dir/$name.ifahr" ]; then
        decl=$({ printf 'sigs\n%s\n' "$name.ifahr"; cat "$dir/$name.ifahr"; } | "$exe" 2> /dev/null | awk '$1 == "host" { print $3 }')
        caps=$(printf '%s\n%s\n' "$caps" "$decl")
    fi
    caps=$(printf '%s\n' "$caps" | sed '/^$/d' | sort -n -u)

    # Tier: a certificate makes it proved, a native package trusted-native; a resolved Fahr source is checked.
    if [ -n "$dir" ] && { [ -f "$dir/$name.proved" ] || [ -f "$dir/PROVED" ]; }; then tier=proved
    elif [ -n "$dir" ] && { [ -f "$dir/$name.native" ] || [ -f "$dir/NATIVE" ]; }; then tier=trusted-native
    elif [ -n "$dir" ]; then tier=checked
    else tier=unresolved
    fi

    ver=$(locked "$name" "$source")
    [ -n "$ver" ] || ver=$spec
    srclabel=$source
    case $source in
        registry|git) srclabel="$source $ver" ;;
        folder) srclabel="folder $arg" ;;
    esac
    rebuilt=
    { [ "$spec" = latest ] || [ "$spec" = "*" ]; } && [ "$resolve" = build ] && rebuilt=1

    if [ -n "$json" ]; then
        items=
        for c in $caps; do
            nm=$(capname "$c")
            items="$items{\"n\":$c,\"name\":\"$nm\"},"
        done
        items=${items%,}
        printf '{"library":"%s","source":"%s","version":"%s","tier":"%s","capabilities":[%s],"capability_source":"%s","rebuilt_each_build":%s}\n' \
            "$(jstr "$name")" "$source" "$(jstr "$ver")" "$tier" "$items" "$capsource" "${rebuilt:+true}${rebuilt:-false}"
    else
        shown=
        for c in $caps; do
            nm=$(capname "$c")
            if [ -n "$nm" ]; then shown="$shown, $c ($nm)"; else shown="$shown, $c"; fi
        done
        shown=${shown#, }
        [ -n "$shown" ] || shown="—"
        [ -n "$rebuilt" ] && srclabel="$srclabel (re-resolved every build)"
        printf '%-16s %-26s %-14s %s\n' "$name" "$srclabel" "$tier" "$shown"
    fi
done <<EOF
$libs
EOF

[ "$had_lock" = 1 ] || rm -f "$root/fahr.lock"

if [ -n "$pkg" ] && [ -z "$found" ]; then
    echo "frc trust: the project has no dependency $pkg" >&2
    exit 2
fi
exit 0
