#!/usr/bin/env python3
"""Checks the language reference: every example on a docs/reference page does what the page says. An example marked fahr has to compile, and
one marked fahr-refused has to be refused. Each page has a description, is linked from the index, and its own links reach a page that exists.

A runnable example is also built to a program and run, and its runtime behaviour is checked against the page. This is the expected-result
convention, documented once here and used on every runnable example:

  * A ```fahr``` example is a runnable program, with a main (or an entry the config names). Right after it, following a "Result:" line, it
    carries a ```text``` fenced block that says what running it does:

        ```fahr
        ngc panic i64 main() {
            ret 0;
        }
        ```

        Result:

        ```text
        exit 0
        ```

  * The block's first line is `exit N`: the exit code the program must give. The return type picks the exit code, so a `main` that `ret 0`
    gives `exit 0`, and a mode such as `assertive` that stops a run gives its own code (126).
  * To also check what the program prints, a line `stdout:` follows, and every line after it is the output the program must write, verbatim:

        ```text
        exit 0
        stdout:
        hello
        ```

    Without a `stdout:` line the output is not checked, only the exit code.
  * The exit code is always checked for a runnable example, so every ```fahr``` example needs a Result block. A ```fahr-refused``` example
    is refused by the compiler and is never built or run, so it has no Result block.

usage: check_reference.py [MFC]    MFC is where mfc is, and otherwise it is looked for next to this repository, as check_frc.py does.
                                   MFAHR is microFahr's build folder, with nfas and mfrun, used to build and run the examples; otherwise it
                                   too is looked for next to this repository. In a worktree, where microFahr is not a sibling, set both.
"""
import glob
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REF = os.path.join(ROOT, "docs", "reference")
FRC = os.path.join(ROOT, "build", "frc")
FRC_CLI = os.path.join(ROOT, "frc", "frc")
MFC = os.environ.get("MFC") or (sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "..", "microFahr", "build", "mfc"))
# microFahr's assembler and runner, as frc build uses them. The frc launcher resolves MFAHR the same way; we resolve it here too so we can
# check the tools are there and hand the launcher exactly the folder we checked.
TOOLS = os.environ.get("MFAHR") or os.path.join(ROOT, "..", "microFahr", "build")
# frc's sources, in the order mfc takes them, as frc/sources.txt lists them for check_frc.py and frc update too.
FILES = [line[:-len(".mfahr")] for line in open(os.path.join(ROOT, "frc", "sources.txt")).read().split("\n") if line.endswith(".mfahr")]

# An optional fahr-config block, a fahr example, then optionally a Result block: "Result:" and a ```text``` block with
# the expected run. A ```fahr-config``` block written right before an example becomes a fahr.config beside it, so an
# example that needs project configuration (such as recursion, which is refused unless the config enables it) can be
# checked, built and run. The groups are: config (or empty), kind, code, result.
EXAMPLE = re.compile(r"(?:```fahr-config\n(.*?)```\s*)?```(fahr(?:-refused)?)\n(.*?)```(?:\s*Result:\s*```text\n(.*?)```)?", re.S)

# Absolute or private filesystem paths that must never appear on a published page: they leak a local machine's layout and resolve
# nowhere for a reader. Matched as plain substrings.
PRIVATE_PATHS = ("/private", "/Users", "/tmp", "file://")


def check_static():
    """A guard, run before anything is built: the reference carries no private-repo references and no absolute or private paths.

    microFahr is a private repository, so every link to it 404s for a public reader; and an absolute path such as /Users/... is
    a leak that resolves on no one else's machine. Scans every file under docs/reference and returns a list of 'file:line: why'
    for each offending line. 'microfahr' (any case) also catches 'github.com/PUtils/microFahr'; it does not match 'nanofahr',
    which is a different, public project.
    """
    problems = []
    for path in sorted(glob.glob(os.path.join(REF, "**", "*"), recursive=True)):
        if not os.path.isfile(path):
            continue
        rel = os.path.relpath(path, ROOT)
        try:
            with open(path, encoding="utf8") as f:
                lines = f.read().split("\n")
        except (UnicodeDecodeError, OSError):
            continue  # a binary or unreadable file carries no reference to catch
        for n, line in enumerate(lines, 1):
            if "microfahr" in line.lower():
                problems.append(f"{rel}:{n}: a microFahr reference (microFahr is a private repository)")
            for tok in PRIVATE_PATHS:
                if tok in line:
                    problems.append(f"{rel}:{n}: an absolute or private path '{tok}'")
    return problems


def build():
    """Builds frc with mfc, as check_frc.py does, so the reference is checked against the compiler in this checkout."""
    subprocess.run([sys.executable, os.path.join(ROOT, "frc", "tables.py"), "--check"], check=True)
    os.makedirs(os.path.dirname(FRC), exist_ok=True)
    if os.path.exists(FRC):
        os.remove(FRC)  # macOS stops a program whose file was written over.
    subprocess.run([MFC] + [os.path.join(ROOT, "frc", f + ".mfahr") for f in FILES] + ["-o", FRC], check=True)


# frc reads a command, then the file's name, then its source, as check_frc.py drives it. check says nothing and exits 0 when a program is right,
# and exits 1 when it is refused. With a config, the example needs its fahr.config beside it, so the check goes through the
# `frc` launcher in a temp folder (it finds fahr.config and frames the config the same way a real project build does).
def check(src, config=None):
    if config is None:
        r = subprocess.run([FRC], input=f"check\na.fahr\n{src}\n".encode(), capture_output=True, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace")
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        with open(os.path.join(d, "a.fahr"), "w", encoding="utf8") as f:
            f.write(src)
        with open(os.path.join(d, "fahr.config"), "w", encoding="utf8") as f:
            f.write(config)
        env = dict(os.environ, MFAHR=TOOLS, FRC_COLOR="never")
        r = subprocess.run([FRC_CLI, "check", "a.fahr"], cwd=d, capture_output=True, env=env, timeout=300)
        return r.returncode, (r.stdout + r.stderr).decode(errors="replace")


# Builds the example to a program with `frc build`, which assembles it with nfas and packs it with the runner, then runs it. Returns the exit
# code and what it printed, or (None, message) when the build fails.
def build_and_run(src, config=None):
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "a.fahr")
        with open(path, "w", encoding="utf8") as f:
            f.write(src)
        if config is not None:
            with open(os.path.join(d, "fahr.config"), "w", encoding="utf8") as f:
                f.write(config)
        out = os.path.join(d, "a.out")
        env = dict(os.environ, MFAHR=TOOLS)
        b = subprocess.run([FRC_CLI, "build", path, "-o", out], capture_output=True, env=env, timeout=300)
        if b.returncode != 0:
            return None, (b.stdout + b.stderr).decode(errors="replace").strip()
        r = subprocess.run([out], stdin=subprocess.DEVNULL, capture_output=True, timeout=300)
        return r.returncode, r.stdout.decode(errors="replace")


# Reads a Result block. Returns (exit_code, expected_stdout_or_None), or (None, message) when the block is malformed.
def parse_result(block):
    lines = block.rstrip("\n").split("\n")
    m = re.match(r"exit (\d+)$", lines[0]) if lines else None
    if not m:
        return None, "its Result block must start with a line 'exit N'"
    stdout = None
    if "stdout:" in lines:
        stdout = "\n".join(lines[lines.index("stdout:") + 1:])
    return int(m.group(1)), stdout


def main():
    # The static guard runs first, before any build and independent of the toolchain, so it reports on every checkout.
    problems = check_static()
    if problems:
        print("FAIL reference guard:\n  " + "\n  ".join(problems))
        return 1
    if not os.path.exists(MFC):
        sys.exit(f"check_reference: mfc is not at {MFC}: build microFahr, or say where it is with MFC, so frc can be built")
    for tool in ("nfas", "mfrun"):
        if not os.path.exists(os.path.join(TOOLS, tool)):
            sys.exit(f"check_reference: {tool} is not in {TOOLS}: build microFahr, or say where it is with MFAHR, so the examples can be built and run")
    build()
    pages = {os.path.basename(p)[:-3] for p in glob.glob(os.path.join(REF, "*.md"))}
    with open(os.path.join(REF, "README.md"), encoding="utf8") as f:
        index = f.read()
    bad = []
    examples = 0
    ran = 0
    for page in sorted(pages - {"README"}):
        if f"({page}.md)" not in index:
            bad.append(f"{page}.md is not linked from the index")
        with open(os.path.join(REF, page + ".md"), encoding="utf8") as f:
            text = f.read()
        if "## Description" not in text:
            bad.append(f"{page}.md has no Description")
        for link in re.findall(r"\]\(([\w-]+)\.md\)", text):
            if link not in pages:
                bad.append(f"{page}.md links to {link}.md, which does not exist")
        for config, kind, code, result in EXAMPLE.findall(text):
            config = config or None
            examples += 1
            status, out = check(code, config)
            if kind == "fahr-refused":
                if status != 1:
                    bad.append(f"{page}.md: its example should be refused, and exited {status}")
                if result:
                    bad.append(f"{page}.md: a refused example is not run, so it must have no Result block")
                continue
            # A runnable example: it compiles, and running it does what its Result block says.
            if status != 0:
                bad.append(f"{page}.md: its example does not compile: {out.strip()}")
                continue
            if not result:
                bad.append(f"{page}.md: its runnable example has no Result block, so its run is not checked")
                continue
            want_exit, want_out = parse_result(result)
            if want_exit is None:
                bad.append(f"{page}.md: {want_out}")
                continue
            got_exit, got_out = build_and_run(code, config)
            ran += 1
            if got_exit is None:
                bad.append(f"{page}.md: its example does not build: {got_out}")
            elif got_exit != want_exit:
                bad.append(f"{page}.md: its example exits {got_exit}, and the page says {want_exit}")
            elif want_out is not None and got_out.rstrip("\n") != want_out.rstrip("\n"):
                bad.append(f"{page}.md: its example prints {got_out!r}, and the page says {want_out!r}")
    if examples == 0:
        bad.append("no examples were found, so this checked nothing")
    if bad:
        print("FAIL reference:\n  " + "\n  ".join(bad))
        return 1
    print(f"PASS reference: {len(pages) - 1} pages, {examples} examples, {ran} built and run")
    return 0


if __name__ == "__main__":
    sys.exit(main())
