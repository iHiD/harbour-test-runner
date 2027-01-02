#!/usr/bin/env sh

# Synopsis:
# Write the @launched line, with every feature of the runner.

# Output:
# The line, on stdout.
# Each hook in program-support/hooks/ names its feature on a line that starts "// Feature: ".

features="programs.stdout"
for hook in "$(dirname "$0")"/../program-support/hooks/*.prg; do
    feature="$(sed -n 's|^// Feature: ||p' "${hook}")"
    if [ -n "${feature}" ]; then
        features="${features}	${feature}"
    fi
done
printf '@launched\t%s\n' "${features}"
