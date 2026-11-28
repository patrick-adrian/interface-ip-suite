#!/usr/bin/env bash
#
# run_regression.sh - Run the tests in a regression list.
#
# Usage:  ./scripts/run_regression.sh <path/to/list> [more lists...]
#         (or: make regress LIST=<path/to/list>)
#
# List format: one run per line; '#' starts a comment.
#     <test> [CFG=<cfg>] [SEED=<n>|random] [SEEDS=<n>,<n>,...] [+PLUSARG[=value] ...]
#
# Each block/configuration is compiled once and every test runs from that
# build (+TEST=<name>). Results go to reports/regressions/<timestamp>_<list>/:
#     <test>_<cfg>_s<seed>/sim.log     simulator output (written by make run)
#     <test>_<cfg>_s<seed>/run.log     full make run output, checked for pass/fail
#     <test>_<cfg>_s<seed>/func_cov.csv functional coverage of that run
#     build_<block>_<cfg>.log          build output
#     summary.txt                      one line per run plus totals
#     func_cov_merged.txt              coverage merged across all runs
#     sva_covers.txt                   SVA cover hits (COV=1 regressions only)
#
# A run passes only if the simulator exits 0, the log contains the
# "TEST PASSED" banner, and the log has no error or fatal messages.
#
# Environment: SIM=verilator|xsim (default verilator)
#              COV=1  build with code and SVA cover collection
#
# Written for bash 3.2 (the macOS /bin/bash): no associative arrays.

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <regression_list> [more lists...]" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SIM="${SIM:-verilator}"

LISTS=()
for l in "$@"; do
    if [[ ! -f "$l" ]]; then
        echo "Error: regression list not found: $l" >&2
        exit 1
    fi
    LISTS+=("$(cd "$(dirname "$l")" && pwd)/$(basename "$l")")
done
cd "$ROOT_DIR"

NAME="$(basename "${LISTS[0]}" .list)"
[[ ${#LISTS[@]} -gt 1 ]] && NAME="${NAME}_and_$(( ${#LISTS[@]} - 1 ))_more"
RESULTS_DIR="reports/regressions/$(date +%Y%m%d_%H%M%S)_${NAME}"
mkdir -p "$RESULTS_DIR"

# ------------------------------------------------------------------------------
# Parse the lists into runs: "test|cfg|seed|plusargs"
# ------------------------------------------------------------------------------
RUNS=()
for list in "${LISTS[@]}"; do
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        read -r -a tok <<< "$line"
        [[ ${#tok[@]} -eq 0 ]] && continue
        test="${tok[0]}"; cfg="default"; seeds="1"; plusargs=""
        for t in "${tok[@]:1}"; do
            case "$t" in
                CFG=*)   cfg="${t#CFG=}" ;;
                SEED=*)  seeds="${t#SEED=}" ;;
                SEEDS=*) seeds="${t#SEEDS=}" ;;
                +*)      plusargs="${plusargs} ${t}" ;;
                *) echo "Error: ${list}: unrecognized option '${t}' for ${test}" >&2; exit 1 ;;
            esac
        done
        IFS=',' read -r -a seed_list <<< "$seeds"
        for s in "${seed_list[@]}"; do
            if [[ "$s" == "random" ]]; then s=$(( (RANDOM << 15 | RANDOM) + 1 )); fi
            RUNS+=("${test}|${cfg}|${s}|${plusargs# }")
        done
    done < "$list"
done

if [[ ${#RUNS[@]} -eq 0 ]]; then
    echo "No tests found in: ${LISTS[*]}"
    exit 0
fi

echo "Regression: ${#RUNS[@]} run(s), SIM=${SIM}"
echo "Results:    ${RESULTS_DIR}"
echo ""

# ------------------------------------------------------------------------------
# Run
# ------------------------------------------------------------------------------
PASS_COUNT=0
FAIL_COUNT=0
SUMMARY_LINES=()
BUILT_OK=" "
BUILT_FAILED=" "

for run in "${RUNS[@]}"; do
    IFS='|' read -r test cfg seed plusargs <<< "$run"
    block="$(make -s print-BLOCK TEST="$test" 2>/dev/null)"
    if [[ -z "$block" ]]; then
        printf "%-44s %-8s %-10s FAIL (unknown test)\n" "$test" "$cfg" "s$seed"
        SUMMARY_LINES+=("$(printf "%-44s %-8s %-10s FAIL  unknown test" "$test" "$cfg" "s$seed")")
        ((FAIL_COUNT++))
        continue
    fi

    key="${block}_${cfg}"
    build_log="${RESULTS_DIR}/build_${key}.log"
    if [[ "$BUILT_OK" != *" $key "* && "$BUILT_FAILED" != *" $key "* ]]; then
        echo "Building ${block} CFG=${cfg}..."
        if make build SIM="$SIM" BLOCK="$block" CFG="$cfg" > "$build_log" 2>&1; then
            BUILT_OK="${BUILT_OK}${key} "
        else
            BUILT_FAILED="${BUILT_FAILED}${key} "
            echo "  build failed, see ${build_log}"
        fi
    fi

    run_dir="${RESULTS_DIR}/${test}_${cfg}_s${seed}"
    mkdir -p "$run_dir"
    # Not sim.log: make run tees the simulator output there itself.
    sim_log="${run_dir}/run.log"
    printf "%-44s %-8s %-10s " "$test" "$cfg" "s$seed"

    if [[ "$BUILT_OK" != *" $key "* ]]; then
        echo "FAIL (build)"
        SUMMARY_LINES+=("$(printf "%-44s %-8s %-10s FAIL  build failed" "$test" "$cfg" "s$seed")")
        ((FAIL_COUNT++))
        continue
    fi

    start=$(date +%s)
    make run SIM="$SIM" TEST="$test" CFG="$cfg" SEED="$seed" \
         RUN_DIR="$run_dir" PLUSARGS="$plusargs" > "$sim_log" 2>&1
    rc=$?
    secs=$(( $(date +%s) - start ))

    reason=""
    if [[ $rc -ne 0 ]]; then
        reason="exit code ${rc}"
    elif ! grep -q "^TEST PASSED" "$sim_log"; then
        reason="no TEST PASSED banner"
    elif grep -Eq "^%(Error|Fatal)|\] (ERROR|FATAL) |%Fatal" "$sim_log"; then
        reason="error messages in log"
    fi

    if [[ -z "$reason" ]]; then
        echo "PASS  (${secs}s)"
        SUMMARY_LINES+=("$(printf "%-44s %-8s %-10s PASS  %ss" "$test" "$cfg" "s$seed" "$secs")")
        ((PASS_COUNT++))
    else
        first_err="$(grep -Em1 "\] (ERROR|FATAL) |%Error|%Fatal" "$sim_log" | cut -c1-160)"
        echo "FAIL  (${reason})"
        [[ -n "$first_err" ]] && echo "      ${first_err}"
        SUMMARY_LINES+=("$(printf "%-44s %-8s %-10s FAIL  %s" "$test" "$cfg" "s$seed" "$reason")")
        ((FAIL_COUNT++))
    fi
done

# ------------------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------------------
SUMMARY_FILE="${RESULTS_DIR}/summary.txt"
{
    echo "REGRESSION SUMMARY"
    echo "------------------"
    echo "Lists: ${LISTS[*]#"$ROOT_DIR"/}"
    echo "SIM:   ${SIM}"
    echo "Date:  $(date)"
    echo "Git:   $(git rev-parse --short HEAD 2>/dev/null || echo 'no commits')$(git diff --quiet 2>/dev/null || echo ' (uncommitted changes)')"
    echo ""
    for line in "${SUMMARY_LINES[@]}"; do echo "$line"; done
    echo ""
    echo "PASS: ${PASS_COUNT}"
    echo "FAIL: ${FAIL_COUNT}"
} > "$SUMMARY_FILE"

COV_FILES=( $(find "$RESULTS_DIR" -name func_cov.csv 2>/dev/null) )
if [[ ${#COV_FILES[@]} -gt 0 ]]; then
    python3 "$SCRIPT_DIR/merge_coverage.py" "${COV_FILES[@]}" > "${RESULTS_DIR}/func_cov_merged.txt" 2>&1 || true
fi
SVA_FILES=( $(find "$RESULTS_DIR" -name coverage.dat 2>/dev/null) )
if [[ ${#SVA_FILES[@]} -gt 0 ]]; then
    python3 "$SCRIPT_DIR/sva_cover_report.py" "${SVA_FILES[@]}" > "${RESULTS_DIR}/sva_covers.txt" 2>&1 || true
fi

echo ""
echo "PASS: ${PASS_COUNT}"
echo "FAIL: ${FAIL_COUNT}"
if [[ -f "${RESULTS_DIR}/func_cov_merged.txt" ]]; then
    echo ""
    grep -E "^(Merged|  [a-z0-9_]+ +[0-9.]+%)" "${RESULTS_DIR}/func_cov_merged.txt" | head -40
fi
if [[ -f "${RESULTS_DIR}/sva_covers.txt" ]]; then
    echo ""
    head -1 "${RESULTS_DIR}/sva_covers.txt"
    grep "NEVER HIT" "${RESULTS_DIR}/sva_covers.txt"
fi
echo ""
echo "Summary saved to: ${SUMMARY_FILE}"

[[ $FAIL_COUNT -eq 0 ]]
