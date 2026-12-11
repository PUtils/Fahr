#!/bin/sh
# frc check on a whole project. The frc launcher runs this as project.sh FRC FOLDER CONCISE PEDANTIC FIRST JSON.
#
# It checks fahr.config, if FOLDER has one, and then each .fahr file under FOLDER, other than in a folder whose name starts with a dot or in
# build, and tells all their errors and warnings at once, file by file. A fahr.config with an error stops it, as no file can be read without
# it. In the long form, it ends with how many errors the project has. A log that fahr.config's report names gets all of it.
here=$(dirname "$0")
frc=$1 dir=$2 concise=${3:+--concise} pedantic=${4:+--pedantic} first=${5:+--first} json=${6:+--json}
tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM

# Each run of frc on one file writes no log: the project's is written once, at the end.
FRC_LOG=no
export FRC_LOG
# Each run writes to a file here, so whether there is colour is decided for all of them, as frc decides it for one.
if [ -z "${FRC_COLOR:-}" ]; then
    if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ -z "$json" ]; then FRC_COLOR=always; else FRC_COLOR=never; fi
fi
export FRC_COLOR
esc=$(printf '\033')
config=
[ -f "$dir/fahr.config" ] && config=${dir%/}/fahr.config
config=${config#./}

if [ -n "$config" ]; then
    "$frc" check $concise $json $pedantic "$config" > "$tmp/all" 2>&1 < /dev/null
    status=$?
    if [ $status -ne 0 ]; then cat "$tmp/all"; exit $status; fi
fi
find "$dir" -mindepth 1 \( -name '.?*' -o -name build \) -prune -o -name '*.fahr' -type f -print | sed 's|^\./||' | LC_ALL=C sort > "$tmp/files"

status=0 errors=0 bad=0 files=0
while IFS= read -r f; do
    files=$((files + 1))
    "$frc" check $concise $json $pedantic $first "$f" > "$tmp/one" 2>&1 < /dev/null
    s=$?
    [ $s -gt $status ] && status=$s
    n=$(sed "s/$esc\[[0-9;]*m//g" "$tmp/one" | grep -c -e ': error: ' -e '^line [0-9]* in .* has an error!$' -e '"severity":"error"')
    [ "$n" -gt 0 ] && bad=$((bad + 1)) errors=$((errors + n))
    cat "$tmp/one" >> "$tmp/all"
done < "$tmp/files"

if [ $errors -gt 0 ] && [ -z "$concise" ] && [ -z "$json" ] && ! sed "s/$esc\[[0-9;]*m//g" "$tmp/all" | grep -q ': error: '; then
    s=s; [ $errors -eq 1 ] && s=
    printf 'the project has %s error%s, in %s of its %s files\n' "$errors" "$s" "$bad" "$files" >> "$tmp/all"
fi
cat "$tmp/all"

# The log that fahr.config's report names, next to fahr.config, with a number added to its name if there is one already.
if [ -n "$config" ] && [ -s "$tmp/all" ] && [ -x "$here/../build/frc" ]; then
    tab=$(printf '\t')
    report=$({ printf 'options x.fahr\n%s\n' "$config"; cat "$config"; } | "$here/../build/frc" 2> /dev/null | sed -n 2p)
    case "$report" in
        *"$tab"*)
            logdir=${report#*"$tab"} logname=${logdir#*"$tab"} logdir=${logdir%%"$tab"*}
            case "$logdir" in /*) d=$logdir ;; *) d=$dir/$logdir ;; esac
            if mkdir -p "$d"; then
                case "$logname" in ?*.*) stem=${logname%.*} ext=.${logname##*.} ;; *) stem=$logname ext= ;; esac
                log=$d/$logname i=0
                while [ -e "$log" ]; do i=$((i + 1)); log=$d/$stem-$i$ext; done
                sed "s/$esc\[[0-9;]*m//g" "$tmp/all" > "$log"
            fi ;;
    esac
fi
exit $status
