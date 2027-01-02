#!/usr/bin/env sh

# Synopsis:
# Turn the compiler's errors into @error_raised events.

# Arguments:
# $1: the file that holds the compiler's error output

# Output:
# One @error_raised line for each error, on stdout.
# An error looks like "main.prg(3) Error E0020  Incomplete statement or unbalanced delimiters".
# Errors about the program's structure, such as an unclosed IF, are of the kind syntax, and the rest compile.
# The compiler carries on after a syntax error and reports others that it caused, so only the first syntax error is sent.
# The line is empty for an error in another file.

tr -d '\r' < "$1" | awk '
function escape(text) {
    gsub(/\\/, "\\\\", text)
    gsub(/\t/, "\\t", text)
    return text
}
BEGIN {
    split("E0006 E0007 E0010 E0011 E0012 E0013 E0014 E0015 E0016 E0017 E0019 E0020 E0026 E0030 E0046 E0071 E0072 E0073", codes, " ")
    for (i in codes) syntax[codes[i]] = 1
}
match($0, /^[^ (]+\([0-9]+\) Error [EF][0-9]+  /) {
    raw = $0
    file = substr($0, 1, index($0, "(") - 1)
    line = substr($0, index($0, "(") + 1)
    line = substr(line, 1, index(line, ")") - 1)
    code = $3
    message = substr($0, RLENGTH + 1)
    kind = (code in syntax) ? "syntax" : "compile"
    if (file != "main.prg") line = ""
    event = sprintf("@error_raised\t%s\t%s\t%s\t%s\tfile\t%s\traw\t%s", kind, line, code, escape(message), escape(file), escape(raw))
    if (kind == "syntax") {
        if (first_syntax == "") first_syntax = event
    } else {
        others = others event "\n"
    }
}
END {
    if (first_syntax != "") print first_syntax
    else printf "%s", others
}
'
