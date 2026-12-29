# frc build's progress display: progress.sh starts it on the terminal, with its events on stdin, one a line.
#
#   t                 a tick, 25 a second: the bars move a part of the way to where they should be, and are drawn
#   plan N            N more steps are known to come
#   file STEPS NAME   NAME is the file worked on now, with STEPS steps; STEPS 0 goes on with NAME as it was left
#   step LABEL        the next step begins, the one before it is done
#   parts N           the step now is in N parts, each told by a part
#   part LABEL        the next part of the step begins
#   target PCT NAME   a target the build makes, and how far it is made, in percent
#   code N UNIT       N instructions of UNIT (nanoFahr, native) are generated, in all so far
#   done USER SYS     the CPU time of the build's processes that have ended, as the shell's times says it (1m2.345s)
#   cpu PID CS        a process of the build running now has used CS hundredths of a second of CPU time
#   res KIB N         the build's processes running now, N of them, have KIB of resident memory
#   clock S           the build has run S whole seconds
#   plan 1 module     a module is known, whose check is a step
#
# The time is the clock's, made smooth by the ticks: a tick is measured against the clock as it goes. What is left is
# estimated from the build's own heavy steps (each module's check, the program's check, its compile): how long those done
# took on average, times those known to come, less how far the one now is. It shows once one is done, and it does not know
# of modules not found yet.
#                     The CPU time shown is what has ended and what runs now, and it never goes back.
#   end [ok]          the build is over: the display is taken away. With ok, the build was made: the display shows it whole,
#                     every bar full and the count of code generated up to its number, for seven ticks first. frc writes
#                     its code all at once at the end, so the count is only known then; without these ticks it would not be seen.
#
# What the bars show is only ever the steps done, and the part of a step done; the ticks make the bars go there smoothly,
# and turn the spinner, but never move them on by themselves. The whole build's bar never goes back, even when more
# files come to be known.
#
# The counts of instructions generated count up to the number made, as the bars do.
#
# cols and rows are the terminal's size, colour 1 for colour, utf 1 for block characters (otherwise #).
BEGIN {
    E = sprintf("%c", 27)
    banner[1] = "    ______      __"
    banner[2] = "   / ____/___ _/ /_  _____"
    banner[3] = "  / /_  / __ `/ __ \\/ ___/"
    banner[4] = " / __/ / /_/ / / / / /"
    banner[5] = "/_/    \\__,_/_/ /_/_/"
    # A blue to violet fall down the letters, in 256 colours, or plain bold cyan where the terminal has fewer.
    split("39 38 33 63 99", shade, " ")
    many = ENVIRON["TERM"] ~ /256|direct|truecolor|kitty|alacritty|wezterm|ghostty/ || ENVIRON["COLORTERM"] != ""
    cols += 0
    rows += 0
    width = cols - 1
    # Too narrow or too low for the bars: nothing is drawn. The banner only where there is room for it too.
    quiet = width < 30 || (rows > 0 && rows < 12)
    withbanner = rows == 0 || rows >= 19
    if (utf) {
        split("▏ ▎ ▍ ▌ ▋ ▊ ▉", eighth, " ")
        full = "█"; empty = "·"; sep = " · "
        split("⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏", spin, " "); spins = 10
    } else {
        full = "#"; empty = " "; sep = " - "
        split("| / - \\", spin, " "); spins = 4
    }
    total = 0; done = 0; instep = 0; parts = 0; partsin = 0
    shown = 0; fshown = 0; top = 0
    ticks = 0; drawn = 0; ntargets = 0; nunits = 0
}
function sgr(c) { return colour ? E "[" c "m" : "" }
function at(n) { return n < 0 ? 0 : (n > 1 ? 1 : n) }
# A bar of w cells, filled to f of it, its filled cells in colour c.
function bar(f, w, c,    cells, n, i, s, rest) {
    cells = f * w
    n = int(cells)
    s = sgr(c)
    for (i = 0; i < n; i++) s = s full
    rest = cells - n
    if (n < w) {
        if (utf && int(rest * 8) > 0) { s = s eighth[int(rest * 8)]; n++ }
        s = s sgr(0) sgr(2)
        for (; n < w; n++) s = s empty
    }
    return "[" s sgr(0) "]"
}
# The part of the step now that is done.
function partdone() { return instep && parts > 0 ? at((partsin > 0 ? partsin - 1 : 0) / parts) : 0 }
# Where each bar should be.
function goal() {
    p = total > 0 ? at((done + partdone()) / total) : 0
    if (p > top) top = p
    if ((cur in steps) && steps[cur] > 0) fgoal = at((fdone[cur] + partdone()) / steps[cur]); else fgoal = 0
}
function clip(s, w) { return length(s) > w ? substr(s, 1, w > 1 ? w - 1 : 0) "~" : s }
function pct(f) { return sprintf("%3d%%", int(f * 100 + 0.0001)) }
function mib(k) { return k >= 1048576 ? sprintf("%.1f GB", k / 1048576) : sprintf("%d MB", k / 1024 + 0.5) }
function now(    t) {
    t = ticks * (spt > 0 ? spt : 0.043)
    if (t < csec) t = csec
    if (t > csec + 1 && csec > 0) t = csec + 1
    if (t < lastnow) t = lastnow
    lastnow = t
    return t
}
function dur(t) { return t < 60 ? sprintf("%.1f s", t) : sprintf("%d:%02d", int(t / 60), int(t) % 60) }
function heavy(l) { return l == "checking" || l == "checking names, types and proofs" || l == "compiling" || l == "checking and compiling" }
# What is left, estimated: the checks to come, each as long as those done took on average, and the compile of the whole
# program, which reads every file again: about a sixth of a check a file, as measured on a build of twenty modules, and
# never less than one check.
function left(    t, n, into, comp, rest) {
    if (hdone < 1) return -1
    t = htime / hdone
    comp = 0.16 * t * (nmods + 1)
    if (comp < t) comp = t
    if (stepl == "assembling" || stepl == "linking") return 0
    if (instep && (stepl == "compiling" || stepl == "checking and compiling")) { into = now() - stepstart; return comp > into ? comp - into : 0 }
    n = (whole ? 1 : 0) + nmods - hdone
    rest = 0
    if (instep && heavy(stepl)) { into = now() - stepstart; n--; rest = into < t ? t - into : 0 }
    if (n < 0) n = 0
    return n * t + rest + comp
}
function count(n) {
    if (n < 1000) return sprintf("%d", n)
    if (n < 1e6) return sprintf("%.1fk", n / 1e3)
    if (n < 1e9) return sprintf("%.1fm", n / 1e6)
    return sprintf("%.1fb", n / 1e9)
}
# The display's lines below the banner, in body[1..nbody].
function add(s) { body[++nbody] = s }
function draw(    bw, name, maxn, tail, i, k, out, nfiles, ndone, t, line) {
    bw = width - 6
    if (bw > 48) bw = 48
    nfiles = 0; ndone = 0
    for (k in steps) { nfiles++; if (fdone[k] >= steps[k]) ndone++ }
    # The files known: the program and the modules counted so far, or those seen, if more.
    if (nmods + 1 > nfiles) nfiles = nmods + 1
    nbody = 0
    tail = nfiles > 1 ? ndone "/" nfiles " files" sep : ""
    tail = tail dur(closing ? finalt : now())
    est = closing ? -1 : left()
    if (est >= 1) tail = tail sep "~" dur(est) " left"; else if (est >= 0) tail = tail sep "under a second left"
    add(sgr(1) "Project compilation:" sgr(0) "  " sgr(2) tail sgr(0))
    add(bar(shown, bw, "1;32") " " sgr(1) pct(shown) sgr(0))
    add("")
    name = cur
    maxn = width - 4
    if (length(name) > maxn) name = "~" substr(name, length(name) - maxn + 2)
    tail = label != "" && length(name) + length(label) + 4 <= width ? "  " sgr(2) label sgr(0) : ""
    add(sgr(36) spin[int(ticks / 2) % spins + 1] sgr(0) " " sgr(1) name sgr(0) tail)
    add(bar(fshown, bw, "36") " " pct(fshown))
    if (ntargets > 0) {
        add("")
        add(sgr(1) "Targets:" sgr(0))
        line = ""; k = 0
        for (i = 1; i <= ntargets; i++) {
            t = "[" sprintf("%d%%", tshown[i] + 0.5) "] " tname[i]
            if (k + length(t) + 3 > width && k > 0) { add(line); line = ""; k = 0 }
            if (k > 0) { line = line sgr(2) " - " sgr(0); k += 3 }
            line = line (tshown[i] >= 99.5 ? sgr(32) : (tshown[i] > 0 ? sgr(33) : sgr(2))) t sgr(0)
            k += length(t)
        }
        add(line)
    }
    if (nunits > 0) {
        add("")
        add(sgr(1) "Codegen:" sgr(0))
        for (i = 1; i <= nunits; i++) add(sgr(35) count(int(cshown[i])) sgr(0) " " uname[i] " instructions generated")
    }
    if (rprocs > 0) {
        add("")
        add(sgr(1) "Resources:" sgr(0))
        add(sgr(33) sprintf("CPU time %.1f s", rcpu / 100) sgr(0) sgr(2) sep sgr(0) sgr(33) "memory " mib(rrss) sgr(0) \
            sgr(2) " (peak " mib(rpeak) ")" sep rprocs (rprocs == 1 ? " process" : " processes") sgr(0))
    }
    out = ""
    if (!drawn) {
        out = E "[?25l"
        if (withbanner) {
            for (i = 1; i <= 5; i++) out = out (colour ? (many ? E "[1;38;5;" shade[i] "m" : E "[1;36m") : "") banner[i] sgr(0) "\n"
            out = out "\n"
            head = 6
        } else head = 0
        drawn = 1
    } else if (lastbody > 1) out = "\r" E "[" (lastbody - 1) "A"
    else out = "\r"
    # More lines than last time: the new ones are made, as the old are written over.
    for (i = 1; i <= nbody; i++) out = out E "[2K" body[i] (i < nbody ? "\n" : "")
    lastbody = nbody
    printf "%s", out
    fflush()
}
function finish() {
    if (drawn) {
        up = head + lastbody - 1
        if (up > 0) printf "\r%s[%dA%s[J%s[?25h", E, up, E, E; else printf "\r%s[J%s[?25h", E, E
        fflush()
        drawn = 0
    }
    # exit runs END, which comes here again, with nothing left to take away.
    exit 0
}
# The step now is done, and the file it is a step of has one more done.
function close_step() {
    if (!instep) return
    done++; fdone[cur]++; instep = 0
    if (heavy(stepl)) { hdone++; htime += now() - stepstart }
}
{
    word = $1
    rest = $0; sub(/^[^ ]* ?/, "", rest)
}
word == "t" {
    ticks++
    goal()
    # A part of the way each tick, at least a little, so the end comes; a jump of a whole file is a third of a second.
    if (shown < top) { shown += (top - shown) * 0.22 + 0.002; if (shown > top) shown = top }
    if (fshown < fgoal) { fshown += (fgoal - fshown) * 0.25 + 0.003; if (fshown > fgoal) fshown = fgoal }
    if (fshown > fgoal) fshown = fgoal
    for (i = 1; i <= ntargets; i++) if (tshown[i] < tgoal[i]) { tshown[i] += (tgoal[i] - tshown[i]) * 0.25 + 0.5; if (tshown[i] > tgoal[i]) tshown[i] = tgoal[i] }
    for (i = 1; i <= nunits; i++) if (cshown[i] < cgoal[i]) { cshown[i] += (cgoal[i] - cshown[i]) * 0.45 + 1; if (cshown[i] > cgoal[i]) cshown[i] = cgoal[i] }
    # Nothing for the first fifth of a second, so a build that is over by then does not flash.
    # The last ticks of a build that was made: each value goes the rest of its way in the ticks left.
    if (closing) {
        ticksleft = 8 - closing
        shown += (1 - shown) / ticksleft; fshown += (1 - fshown) / ticksleft
        for (i = 1; i <= ntargets; i++) tshown[i] += (tgoal[i] - tshown[i]) / ticksleft
        for (i = 1; i <= nunits; i++) cshown[i] += (cgoal[i] - cshown[i]) / ticksleft
    }
    if (ticks >= 5 && !quiet) draw()
    if (closing && ++closing > 7) finish()
    next
}
word == "plan" { total += $2; if ($3 == "module") nmods++; next }
word == "clock" { csec = $2; if (csec >= 2 && ticks > 0) spt = csec / ticks; next }
word == "file" {
    close_step()
    n = rest + 0; sub(/^[^ ]* ?/, "", rest)
    cur = rest
    if (n > 0 && !(cur in steps)) { steps[cur] = n; fdone[cur] = 0 }
    goal(); fshown = fgoal
    label = ""
    next
}
word == "step" {
    close_step(); instep = 1; parts = 0; partsin = 0; label = rest; stepl = rest; stepstart = now()
    if (rest == "checking names, types and proofs") whole = 1
    next
}
word == "parts" { parts = rest + 0; partsin = 0; next }
word == "part" { partsin++; label = rest; next }
word == "target" {
    n = rest + 0; sub(/^[^ ]* ?/, "", rest)
    if (!(rest in tindex)) { tindex[rest] = ++ntargets; tname[ntargets] = rest; tshown[ntargets] = 0 }
    tgoal[tindex[rest]] = n
    next
}
word == "code" {
    n = rest + 0; sub(/^[^ ]* ?/, "", rest)
    if (!(rest in cindex)) { cindex[rest] = ++nunits; uname[nunits] = rest; cshown[nunits] = 0 }
    cgoal[cindex[rest]] = n
    next
}
function secs(s,    m) { m = s; sub(/m.*/, "", m); sub(/^[0-9]*m/, "", s); sub(/s$/, "", s); return m * 60 + s }
function cputime() { if (ended + live > rcpu) rcpu = ended + live }
word == "done" { ended = int((secs($2) + secs($3)) * 100 + 0.5); cputime(); next }
word == "cpu" { sample += $3; next }
word == "res" { live = sample; sample = 0; cputime(); rrss = $2; rprocs = $3; if (rrss > rpeak) rpeak = rrss; next }
word == "end" {
    if (rest != "ok" || !drawn || quiet) finish()
    close_step(); done = total; top = 1
    for (k in steps) fdone[k] = steps[k]
    label = "done"
    finalt = now()
    closing = 1
    next
}
END { finish() }
