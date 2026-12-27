#!/usr/bin/env sh

# Synopsis:
# Build a program, once, before it is run.

# Arguments:
# $1: path to the folder that holds the program

# Output:
# Writes program.hrb to the folder, for bin/run-program.sh to run.
# The exit code is the compiler's.

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/build-program.sh path/to/program/folder/"
    exit 1
fi

if [ -n "${INTEROP_CALLS:-}" ]; then
    printf '@launched\tprograms.stdout\n' > "${INTEROP_CALLS}"
fi

cd "$1" || exit 1

# The compiler takes a list of files and builds them into one portable object, starting with main.prg
{
    echo main.prg
    ls | grep '\.prg$' | grep -vx main.prg
} > program.clp

include_dir="$(dirname "$(command -v harbour)")/../include/harbour"

# The compiler writes its progress to stdout, and its errors and warnings to stderr
harbour @program.clp -gh -n2 -q0 -i"${include_dir}" -oprogram.hrb > /dev/null
