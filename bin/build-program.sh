#!/usr/bin/env sh

# Synopsis:
# Build a program, once, before it is run.

# Arguments:
# $1: path to the folder that holds the program

# Output:
# Writes main.hrb, lib.hrb, launcher.hrb and one hook-<name>.hrb for each hook
# to the folder, for bin/run-program.sh to run.
# The exit code is the compiler's.

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/build-program.sh path/to/program/folder/"
    exit 1
fi

support_dir="$(cd "$(dirname "$0")/../program-support" && pwd)"

# The build keeps one end of the calls pipe open, so the caller reads every line it sends as one stream.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    "$(dirname "$0")/send-features.sh" >&9
fi

cd "$1" || exit 1

include_dir="$(dirname "$(command -v harbour)")/../include/harbour"

# The compiler writes its progress to stdout, and its errors and warnings to stderr.
compile() {
    harbour "$@" -n2 -q0 -i"${include_dir}" > /dev/null
}

# This checks every file together, as one program, and generates no code.
# It reports a function that the student's code defines again, such as Move,
# on its line in main.prg, because main.prg comes last.
{
    ls | grep '\.prg$' | grep -vx main.prg
    echo main.prg
} > check.clp
compile @check.clp -s 2> check-errors.txt
check_exit_code=$?
cat check-errors.txt >&2
if [ "${check_exit_code}" -ne 0 ]; then
    if [ -n "${INTEROP_CALLS:-}" ]; then
        "${support_dir}/../bin/send-compile-errors.sh" check-errors.txt >&9
    fi
    exit "${check_exit_code}"
fi

# The student's code is compiled on its own with -b, so the debugger sees its lines and no others.
compile main.prg -gh -b -omain.hrb || exit $?

ls | grep '\.prg$' | grep -vx main.prg > lib.clp
compile @lib.clp -gh -olib.hrb || exit $?

compile "${support_dir}/launcher.prg" -gh -olauncher.hrb || exit $?
for hook in "${support_dir}"/hooks/*.prg; do
    compile "${hook}" -gh -o"hook-$(basename "${hook}" .prg).hrb" || exit $?
done
