#!/usr/bin/env sh

# Synopsis:
# Test bin/build-program.sh and bin/run-program.sh by building the programs in
# program-tests/ and running them with a stand-in for the caller on the other
# end of the two named pipes.

# Output:
# Outputs what differs from the expected calls, output and exit codes.

# Example:
# ./bin/run-program-tests.sh

exit_code=0
work_dir=$(mktemp -d)

# Copies a program's folder to a place the build can write to, and builds it.
# A folder with only main.prg gets the maze's interop layer and library.
# $1: program folder
build_program() {
    if [ -d "${work_dir}/program" ]; then rm -r "${work_dir}/program"; fi
    cp -r "$1" "${work_dir}/program"
    if [ "$1" != program-tests/does-not-compile ] && [ ! -e "${work_dir}/program/maze.prg" ]; then
        cp program-tests/maze/interop.prg program-tests/maze/maze.prg "${work_dir}/program/"
    fi
    # The build's lines go to a plain file, which it can write without a reader.
    INTEROP_CALLS="${work_dir}/build-calls" \
        bin/build-program.sh "${work_dir}/program" > "${work_dir}/build-output" 2> "${work_dir}/build-errors"
    build_exit_code=$?
}

# Runs the built program, records each line it sends, and answers each one with the given reply.
# $1: reply to each call
run_program() {
    if [ -e "${work_dir}/calls" ]; then rm "${work_dir}/calls" "${work_dir}/replies"; fi
    mkfifo "${work_dir}/calls" "${work_dir}/replies"
    : > "${work_dir}/received"

    INTEROP_CALLS="${work_dir}/calls" INTEROP_REPLIES="${work_dir}/replies" \
        bin/run-program.sh "${work_dir}/program" > "${work_dir}/output" 2>&1 &
    program=$!

    # A program that never opens the pipes would leave these opens waiting, so they run in the background.
    (
        exec 3< "${work_dir}/calls" 4> "${work_dir}/replies"
        while IFS= read -r call <&3; do
            printf '%s\n' "${call}" >> "${work_dir}/received"
            case "${call}" in @*) continue ;; esac
            case "${call}" in
                program_started*) printf 'ok\n' >&4 ;;
                can_*) printf 'ok\ttrue\n' >&4 ;;
                *) printf '%b\n' "$1" >&4 ;;
            esac
        done
    ) &
    caller=$!

    wait "${program}"
    program_exit_code=$?
    # The caller reads the calls pipe until the program has closed it.
    # If the program never opened the replies pipe, this opens it, so the caller can start reading.
    : < "${work_dir}/replies" &
    opener=$!
    wait "${caller}" 2> /dev/null
    kill "${opener}" 2> /dev/null
    wait "${opener}" 2> /dev/null
}

check() {
    if [ "$2" != "$3" ]; then
        echo "$1: expected '$3', got '$2'"
        exit_code=1
    fi
}

echo "maze: building once"
build_program program-tests/maze
check "maze: build exit code" "${build_exit_code}" 0
check "maze: build output" "$(cat "${work_dir}/build-output")" ""

echo "maze: every call gets ok"
run_program 'ok'
check "maze: exit code" "${program_exit_code}" 0
check "maze: features" "$(head -n 1 "${work_dir}/received")" "$(bin/send-features.sh)"
check "maze: calls" "$(grep -v '^@' "${work_dir}/received")" "$(cat program-tests/maze/expected_calls.txt)"
check "maze: output" "$(cat "${work_dir}/output")" ""
check "maze: prints" "$(grep '^@stdout_written' "${work_dir}/received")" "$(printf '@stdout_written\t2\t\\nStarting\n@stdout_written\t8\t\\nFinished')"

echo "maze: a call gets an error"
run_program 'error\tYou walked into a wall.'
check "maze: exit code after an error" "${program_exit_code}" 1
check "maze: calls after an error" "$(tail -n 1 "${work_dir}/received")" "$(printf 'move\t3')"

echo "maze: a call gets done"
run_program 'done'
check "maze: exit code after done" "${program_exit_code}" 0
check "maze: calls after done" "$(tail -n 1 "${work_dir}/received")" "$(printf 'move\t3')"

echo "does-not-compile: the error names its line"
build_program program-tests/does-not-compile
check "does-not-compile: build exit code" "${build_exit_code}" 1
if ! grep -q 'main\.prg(3) Error' "${work_dir}/build-errors"; then
    echo "does-not-compile: expected an error on main.prg(3), got:"
    cat "${work_dir}/build-errors"
    exit_code=1
fi

check "does-not-compile: error events" "$(grep '^@error_raised' "${work_dir}/build-calls")" \
    "$(printf '@error_raised\tsyntax\t3\tE0020\tIncomplete statement or unbalanced delimiters\tfile\tmain.prg\traw\tmain.prg(3) Error E0020  Incomplete statement or unbalanced delimiters')"

echo "compile-errors: one event for each error"
build_program program-tests/compile-errors
check "compile-errors: build exit code" "${build_exit_code}" 1
check "compile-errors: error events" "$(grep '^@error_raised' "${work_dir}/build-calls" | cut -f 1-5)" \
    "$(printf '@error_raised\tcompile\t2\tE0003\tDuplicate variable declaration '"'A'"'\n@error_raised\tcompile\t3\tE0003\tDuplicate variable declaration '"'B'"'')"

echo "runtime-error: the error and the frames of the student's code"
build_program program-tests/runtime-error
run_program 'ok'
check "runtime-error: exit code" "${program_exit_code}" 1
check "runtime-error: error events" "$(grep '^@error' "${work_dir}/received")" \
    "$(printf '@error_raised\truntime\t10\tBASE/1132\tBound error: array access\n@error_frame_added\t10\tmain.prg\tStep\n@error_frame_added\t5\tmain.prg\tMain')"
if ! grep -q 'Called from STEP(10)' "${work_dir}/output"; then
    echo "runtime-error: expected the error on stderr, got:"
    cat "${work_dir}/output"
    exit_code=1
fi

echo "prints: each print with its line"
build_program program-tests/prints
run_program 'ok'
check "prints: exit code" "${program_exit_code}" 0
check "prints: output" "$(cat "${work_dir}/output")" ""
check "prints: prints" "$(grep '^@stdout_written' "${work_dir}/received")" "$(cat program-tests/prints/expected_prints.txt)"

echo "lines: every line and every change to a local variable"
build_program program-tests/lines
run_program 'ok'
check "lines: exit code" "${program_exit_code}" 0
check "lines: calls" "$(grep -v '^@launched' "${work_dir}/received")" "$(cat program-tests/lines/expected_calls.txt)"

echo "long-loop: lines stop after 10,000"
build_program program-tests/long-loop
run_program 'ok'
check "long-loop: exit code" "${program_exit_code}" 0
check "long-loop: lines" "$(grep -c '^@line_started' "${work_dir}/received")" 10000
check "long-loop: lines stopped" "$(grep '^@lines_stopped' "${work_dir}/received")" "$(printf '@lines_stopped\t4')"
check "long-loop: last call" "$(tail -n 1 "${work_dir}/received")" "$(printf 'move\t6')"

echo "redefines-move: the error names the student's line"
build_program program-tests/redefines-move
check "redefines-move: build exit code" "${build_exit_code}" 1
if ! grep -q "main\.prg(5) Error E0002  Redefinition of procedure or function 'MOVE'" "${work_dir}/build-errors"; then
    echo "redefines-move: expected an error on main.prg(5), got:"
    cat "${work_dir}/build-errors"
    exit_code=1
fi

echo "unknown-function: the error names its line"
build_program program-tests/unknown-function
run_program 'ok'
check "unknown-function: exit code" "${program_exit_code}" 1
check "unknown-function: last line" "$(grep '^@line_started' "${work_dir}/received" | tail -n 1)" "$(printf '@line_started\t3')"
check "unknown-function: error event" "$(grep '^@error_raised' "${work_dir}/received")" "$(printf '@error_raised\truntime\t3\tBASE/1001\tUndefined function: MVOE')"
if ! grep -q 'Called from MAIN(3)' "${work_dir}/output"; then
    echo "unknown-function: expected the error on MAIN(3), got:"
    cat "${work_dir}/output"
    exit_code=1
fi

exit ${exit_code}
