# frc build's progress display. The launcher sources this and calls the functions below at the points it really reaches,
# so what is drawn is how far the build is, never a timer.
#
# A build draws only when its stderr is a terminal, TERM is set and is not dumb, CI is unset, and neither --no-progress
# nor FRC_PROGRESS=never turns it off; NO_COLOR draws it without colour. While it draws, everything else the build writes
# to stderr is kept back in a file, and comes out after the display is gone, so an error is never drawn over.
#
# The display is progress.awk, which reads events from a pipe on fd 7, one a line, and redraws on the ticks a small loop
# writes to the same pipe. A run of frc that this build starts (as a module's check) finds the pipe in FRC_PROGRESS_FD
# and reports its own steps into the file being worked on. With no pipe, every function returns at once.
#
#   progress_start NOPROGRESS   the top build: draws if it should
#   progress_plan N             N more steps are known to come, for the whole build's bar
#   progress_mods MODULE...     the modules named, those not known before, are a step each
#   progress_scan MODULE...     the modules named and those they import, as their sources' import lines say, the same
#   progress_file NAME STEPS    the file now worked on, and how many steps it has; STEPS 0 goes on with a file seen before.
#                               In a run this build started, STEPS is how many parts the step it is has, and NAME is not used
#   progress_step LABEL         the next step begins, or in a run this build started, the next part of the step
#   progress_target PCT         how far the target, this machine's runner, is made
#   progress_code FILE          the nanoFahr instructions the assembly FILE has, for the count of code generated
#   progress_done               the CPU time that the processes this frc started and that have ended took; each step says it
#   progress_stop STATUS        takes the display away and writes what was kept back; the launcher's EXIT trap runs it.
#                               With STATUS 0 the display shows the build whole for a moment first (progress.awk says why)
progress_pid= progress_err= progress_tick= progress_seen=
progress_start() {
    [ "${FRC_PROGRESS:-}" = never ] || [ -n "$1" ] || [ -n "${FRC_PROGRESS_FD:-}" ] && return 0
    [ -t 2 ] && [ -n "${TERM:-}" ] && [ "$TERM" != dumb ] && [ -z "${CI:-}" ] || return 0
    mkfifo "$dir0/progress" 2> /dev/null || return 0
    # The size of the terminal drawn on; a terminal that says 0 is taken at LINES and COLUMNS, or 80 wide.
    size=$(stty size <&2 2> /dev/null) || size="0 0"
    rows=${size% *} cols=${size#* }
    [ "${rows:-0}" -gt 0 ] 2> /dev/null || rows=${LINES:-0}
    [ "${cols:-0}" -gt 0 ] 2> /dev/null || cols=${COLUMNS:-80}
    colour=1
    [ -n "${NO_COLOR:-}" ] || [ "${FRC_COLOR:-}" = never ] && colour=
    case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*) utf=1 ;; *) utf= ;; esac
    # Errors drawn in colour on the terminal still are, though stderr is a file until the display is gone.
    [ -z "$colour" ] || [ -n "${FRC_COLOR:-}" ] || FRC_COLOR=always
    LC_ALL=C awk -f "$here/progress.awk" -v rows="$rows" -v cols="$cols" -v colour="$colour" -v utf="$utf" < "$dir0/progress" >&2 &
    progress_pid=$!
    progress_hostname=$(progress_host)
    exec 7> "$dir0/progress" 8>&2 2> "$dir0/progress.err"
    progress_err=$dir0/progress.err
    FRC_PROGRESS_FD=7
    export FRC_PROGRESS_FD
    # 25 ticks a second; where sleep takes whole seconds only, one. It stops with the display, or when this frc is gone, so
    # that the display, at the end of its pipe, takes itself away then too. Every twelfth tick, about twice a second, it says
    # what the build takes from the machine (progress_res), which is one ps.
    (me=$(exec sh -c 'echo $PPID') n=0
     while kill -0 $$ && printf 't\n' >&7; do
         [ $((n % 12)) -eq 0 ] && progress_res "$me"
         n=$((n + 1))
         sleep 0.04 || sleep 1
     done) 2> /dev/null &
    progress_tick=$!
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP
}
# The target this build makes: the runner for this machine, with the program in it. NAME as a person says it.
progress_host() {
    case $(uname -s 2> /dev/null) in Darwin) os=macOS ;; Linux) os=Linux ;; MINGW*|MSYS*|CYGWIN*) os=Windows ;; *) os=$(uname -s) ;; esac
    case $(uname -m 2> /dev/null) in arm64|aarch64) arch=arm64 ;; x86_64|amd64) arch=x86-64 ;; *) arch=$(uname -m) ;; esac
    printf '%s %s\n' "$arch" "$os"
}
progress_target() { [ -n "$progress_pid" ] && printf 'target %s %s\n' "$1" "$progress_hostname" >&7; return 0; }
# How many nanoFahr instructions the assembly FILE has (none yet, for -), counted as nfas counts them (frc/nfdbg.awk does the same).
progress_code() {
    [ -n "$progress_pid" ] || return 0
    [ "$1" = - ] && { printf 'code 0 nanoFahr\n' >&7; return 0; }
    printf 'code %s nanoFahr\n' "$(LC_ALL=C awk '{ s = $0; sub(/[;#].*$/, "", s); gsub(/^[ \t]+|[ \t]+$/, "", s) }
        s == "" { next } s == ".code" { c = 1; next } s == ".data" { c = 0; next } s ~ /^\./ || !c { next }
        s ~ /^[A-Za-z_.][A-Za-z0-9_.]*:/ { sub(/^[A-Za-z_.][A-Za-z0-9_.]*:[ \t]*/, "", s); if (s == "") next }
        { n++ } END { print n + 0 }' "$1")" >&7
}
# What the build takes now, from this frc and every process it started that is still running, leaving out the display and
# the loop that ticks it (TICKER): the CPU time each has used, in hundredths of a second, and their resident memory, in KiB,
# and how many they are; and how long this frc has run, in whole seconds. ps gives times as [[DD-]HH:]MM:SS[.CC].
progress_res() {
    ps -A -o pid=,ppid=,rss=,time=,etime= 2> /dev/null | LC_ALL=C awk -v root=$$ -v skip=" $1 $progress_pid " '
        function secs(s,    f, n) {
            n = split(s, f, /[-:]/)
            if (n == 4) return f[1] * 86400 + f[2] * 3600 + f[3] * 60 + f[4]
            if (n == 3) return f[1] * 3600 + f[2] * 60 + f[3]
            return n == 2 ? f[1] * 60 + f[2] : f[1]
        }
        { kids[$2] = kids[$2] " " $1; rss[$1] = $3; cs[$1] = int(secs($4) * 100 + 0.5)
          if ($1 == root) printf "clock %d\n", secs($5) }
        function walk(p,    k, n, i) {
            if (index(skip, " " p " ")) return
            printf "cpu %s %d\n", p, cs[p]; m += rss[p]; np++
            n = split(kids[p], k, " ")
            for (i = 1; i <= n; i++) walk(k[i])
        }
        END { walk(root); printf "res %d %d\n", m, np }' >&7
}
progress_plan() { [ -n "$progress_pid" ] && printf 'plan %s\n' "$1" >&7; return 0; }
# The modules of a whole-program build, each a step once it is known, so the bar knows them as soon as it can.
progress_mods() {
    [ -n "$progress_pid" ] || return 0
    for progress_m; do
        [ "$progress_m" = -- ] && break
        case " $progress_seen " in *" $progress_m "*) ;; *) progress_seen="$progress_seen $progress_m"; printf 'plan 1 module\n' >&7 ;; esac
    done
}
# The modules a whole-program build will check, found ahead for the display only: the import lines of each module's
# source, read with awk, a level at a time, from the MODULES the program imports, each resolved as the launcher resolves
# it. It is quick, and it is not frc reading Fahr, so it only counts; the build finds the modules itself, and progress_mods
# leaves a module already counted alone.
progress_scan() {
    [ -n "$progress_pid" ] || return 0
    progress_q="$*"
    while [ -n "$progress_q" ]; do
        progress_f=
        for progress_m in $progress_q; do
            case " $progress_seen " in *" $progress_m "*) continue ;; esac
            progress_seen="$progress_seen $progress_m"
            printf 'plan 1 module\n' >&7
            progress_i=$(resolve "$progress_m")
            [ -f "${progress_i%.ifahr}.fahr" ] && progress_f="$progress_f ${progress_i%.ifahr}.fahr"
        done
        [ -n "$progress_f" ] || break
        progress_q=$(LC_ALL=C awk '/^[ \t]*import[ \t]/ { sub(/^[ \t]*import[ \t]+/, ""); sub(/[^A-Za-z0-9_.].*/, ""); print }' $progress_f)
    done
}
progress_file() {
    [ -n "${FRC_PROGRESS_FD:-}" ] || return 0
    if [ -n "$progress_pid" ]; then printf 'file %s %s\n' "$2" "$1" >&7; else printf 'parts %s\n' "$2" >&7; fi
}
progress_step() {
    [ -n "${FRC_PROGRESS_FD:-}" ] || return 0
    if [ -n "$progress_pid" ]; then progress_done; printf 'step %s\n' "$1" >&7; else printf 'part %s\n' "$1" >&7; fi
}
# The CPU time of every process this frc started that has ended, their own processes with them, as the builtin times says
# it on its second line (user, then system, each as 1m2.345s); ps cannot see a process once it has ended.
progress_done() {
    times > "$dir0/progress.t"
    { read -r progress_u progress_s; read -r progress_u progress_s; } < "$dir0/progress.t"
    printf 'done %s %s\n' "$progress_u" "$progress_s" >&7
}
progress_stop() {
    [ -n "$progress_pid" ] || return 0
    progress_done
    if [ "${1:-1}" = 0 ]; then printf 'end ok\n' >&7; else printf 'end\n' >&7; fi
    # Should the display have stopped on its own, the cursor it hid is shown again.
    wait "$progress_pid" 2> /dev/null || printf '\033[?25h' >&8
    kill "$progress_tick" 2> /dev/null
    exec 7>&- 2>&8 8>&-
    progress_pid=
    cat "$progress_err" >&2
}
