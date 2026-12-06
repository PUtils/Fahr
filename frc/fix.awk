# Runs one of fixes.awk's changes on a file, and writes the file with it, or exits with 1 if the change cannot be made there.
#
#   awk -f token.awk -f fixes.awk -f fix.awk -v action=ACTION -v arg=ARG -v row=LINE -v col=COLUMN -v erow=LINE -v ecol=COLUMN -v text=MESSAGE FILE
#
# erow and ecol are where what the error is about ends, its last byte.
#
# Lines that end in a carriage return keep it.
{
    if (sub(/\r$/, "")) cr = "\r"
    lines[NR] = $0
}

END {
    count = NR
    if (!apply(action, arg)) exit 1
    for (i = 1; i <= count; i++) print lines[i] cr
}
