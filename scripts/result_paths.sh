#!/usr/bin/env bash

results_root="results"
run_dir="${results_root}/run"
default_data_dir="${results_root}/default"

# Prefix relative data directories once, preserving absolute paths.
resolve_result_dir() {
    local dir="${1#./}"
    case "$dir" in
        /*|"$results_root"|"$results_root"/*) printf '%s\n' "$dir" ;;
        *) printf '%s/%s\n' "$results_root" "$dir" ;;
    esac
}
