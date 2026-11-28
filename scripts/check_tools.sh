#!/usr/bin/env bash
#
# check_tools.sh - Report which simulation tools are installed.
#
# Required for the default flow: verilator (5.x, with --timing) and z3 (the
# SMT solver Verilator uses for randomize()). Optional: Vivado xsim, gtkwave.

status=0

check() {
    local name="$1" required="$2" version_cmd="$3"
    if command -v "$name" > /dev/null 2>&1; then
        printf "  %-10s %-9s %s\n" "$name" "found" "$(eval "$version_cmd" 2>&1 | head -1)"
    elif [[ "$required" == "required" ]]; then
        printf "  %-10s %-9s %s\n" "$name" "MISSING" "(required)"
        status=1
    else
        printf "  %-10s %-9s %s\n" "$name" "missing" "(optional)"
    fi
}

echo "Required:"
check verilator required "verilator --version"
check z3        required "z3 --version"
check python3   required "python3 --version"
check make      required "make --version"
echo "Optional:"
check xvlog     optional "xvlog --version"
check xelab     optional "xelab --version"
check xsim      optional "xsim --version"
check gtkwave   optional "gtkwave --version"

if command -v verilator > /dev/null 2>&1; then
    major="$(verilator --version | sed -E 's/^Verilator ([0-9]+)\..*/\1/')"
    if [[ "$major" -lt 5 ]]; then
        echo "error: Verilator 5.x or newer is required (--timing)"
        status=1
    fi
fi

[[ $status -eq 0 ]] && echo "OK" || echo "Missing required tools (macOS: brew install verilator z3)"
exit $status
