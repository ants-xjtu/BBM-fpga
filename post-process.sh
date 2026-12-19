#!/usr/bin/env bash
set -e

source ./scripts/result_paths.sh

usage() {
    echo "Usage: $0 [-i RAW_DIR] [-o DATA_DIR | -o DIR -f FILE.csv[,FILE.csv...] ...]" >&2
    exit 1
}

output_dir=
destinations=()
while getopts "i:o:f:" opt; do
    case $opt in
        i) run_dir="$OPTARG" ;;
        o)
            [[ -n $OPTARG && -z $output_dir ]] || usage
            output_dir=$(resolve_result_dir "$OPTARG")
            ;;
        f)
            [[ -n $output_dir && $OPTARG =~ ^[a-z0-9_]+\.csv(,[a-z0-9_]+\.csv)*$ ]] || usage
            IFS=, read -r -a names <<< "$OPTARG"
            for name in "${names[@]}"; do
                destinations+=("$output_dir/$name")
            done
            output_dir=
            ;;
        *) usage ;;
    esac
done
shift $((OPTIND - 1))
[[ -n $run_dir && $# -eq 0 ]] || usage
[[ ${#destinations[@]} -eq 0 || -z $output_dir ]] || usage

run_dir=$(resolve_result_dir "$run_dir")
if ! compgen -G "${run_dir}/*.csv" > /dev/null; then
    echo "Missing raw captures: $run_dir. Run bash run.sh first." >&2
    exit 1
fi

raw_path=$(realpath -- "$run_dir")
prepare_output() {
    local path
    path=$(realpath -m -- "$1")
    if [[ $path != "$(realpath -ms -- "$1")" || $path/ == "$raw_path/"* ]]; then
        echo "Expected an unlinked output directory outside the raw captures: $1" >&2
        exit 1
    fi
    mkdir -p -- "$1"
}

# Decode a fresh set before replacing any metrics from a previous capture.
if (( ${#destinations[@]} )); then
    tables=$(mktemp -d)
else
    output_dir=${output_dir:-$default_data_dir}
    prepare_output "$output_dir"
    tables=$(mktemp -d "$output_dir/.decode.XXXXXX")
fi
trap 'rm -rf -- "$tables"' EXIT
python scripts/merge.py -i "${run_dir}/*.csv" -o "$tables/ila_raw.csv"
python scripts/data_preprocess.py -i "$tables/ila_raw.csv" -o "$tables"

# Compute only the metrics present in this capture.
if [[ -f "${run_dir}/port_tx.csv" && -f "${run_dir}/cell_tx.csv" \
    && -f "$tables/port.csv" ]]; then
    echo "computing port throughput..."
    python scripts/port_throughput.py -i "$tables/port.csv" -o "$tables"
fi

if [[ -f "${run_dir}/buffer_throughput.csv" \
    && -f "$tables/buffer_throughput.csv" ]]; then
    echo "computing buffer throughput..."
    python scripts/buffer_throughput.py -i "$tables/buffer_throughput.csv" -o "$tables"
fi

# Check every requested table and destination before publishing the first file.
if (( ${#destinations[@]} )); then
    for file in "${destinations[@]}"; do
        table="$tables/${file##*/}"
        if [[ ! -f $table || ! -s $table || -L $table ]]; then
            echo "Missing or empty decoded table: ${file##*/}" >&2
            exit 1
        fi
        prepare_output "${file%/*}"
        if [[ -L $file || ( -e $file && ! -f $file ) || ! -w ${file%/*} ]]; then
            echo "Cannot write a regular file at $file" >&2
            exit 1
        fi
    done
    for file in "${destinations[@]}"; do
        cp -T --remove-destination -- "$tables/${file##*/}" "$file"
    done
    exit 0
fi

# A smaller capture must not inherit metrics for probes that were not selected.
for file in "$output_dir"/{port,voq_len,voq_state,sram_voq_len,dram_voq_len,dropped_pkts,tm_dropped_pkts}.csv \
            "$output_dir"/{sram_buffer_usage,dram_buffer_usage,wbuffer_usage}.csv \
            "$output_dir"/{port,buffer,wbuffer_read,dram_total}_throughput.csv \
            "$output_dir"/{sram,dram,tm_dram}_{read,write}_throughput.csv; do
    if [[ -f $file && ! -e $tables/${file##*/} ]]; then
        rm -f -- "$file"
    fi
done
mv -- "$tables"/*.csv "$output_dir/"
