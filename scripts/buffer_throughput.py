import argparse
import math
import os
import sys

import pandas as pd


WINDOW_SIZE = 400
BITS_PER_TRANSFER = 4096
WINDOW_DURATION_SECONDS = 1e-6
INPUT_COLUMN = "buffer_throughput"

BUFFER_GROUPS = [
    "sram_write",
    "sram_read",
    "dram_write",
    "dram_total",
    "wbuffer_read",
    "dram_read",
    "tm_dram_write",
    "tm_dram_read",
]


def parse_bitmap(raw_value, row_number):
    if pd.isna(raw_value):
        raise ValueError(f"row {row_number}: {INPUT_COLUMN} is empty")

    text = str(raw_value).strip()
    if not text:
        raise ValueError(f"row {row_number}: {INPUT_COLUMN} is empty")

    if text.lower().startswith("0x"):
        text = text[2:]

    try:
        value = int(text, 16)
    except ValueError as exc:
        raise ValueError(
            f"row {row_number}: invalid hex value '{raw_value}' in {INPUT_COLUMN}"
        ) from exc

    if value < 0 or value > 0xFFFFFFFF:
        raise ValueError(
            f"row {row_number}: value '{raw_value}' exceeds 32-bit range in {INPUT_COLUMN}"
        )

    return value


def count_completed_ops(window_values):
    completed_ops = {group_name: 0 for group_name in BUFFER_GROUPS}

    for value in window_values:
        for group_index, group_name in enumerate(BUFFER_GROUPS):
            shift = (len(BUFFER_GROUPS) - 1 - group_index) * 4
            if ((value >> shift) & 0xF) == 0xF:
                completed_ops[group_name] += 1

    return completed_ops


def throughput_to_gbps(completed_ops):
    bits_transferred = completed_ops * BITS_PER_TRANSFER
    return bits_transferred / WINDOW_DURATION_SECONDS / 1e9


def process_csv(input_csv, output_dir):
    df = pd.read_csv(input_csv, dtype=str)

    if INPUT_COLUMN not in df.columns:
        raise ValueError(f"missing required column '{INPUT_COLUMN}'")

    os.makedirs(output_dir, exist_ok=True)

    parsed_values = [
        parse_bitmap(raw_value, row_number)
        for row_number, raw_value in enumerate(df[INPUT_COLUMN], start=1)
    ]

    total_rows = len(parsed_values)
    total_windows = math.ceil(total_rows / WINDOW_SIZE) if total_rows else 0

    results = {group_name: [] for group_name in BUFFER_GROUPS}

    for window_index in range(total_windows):
        start = window_index * WINDOW_SIZE
        end = min(start + WINDOW_SIZE, total_rows)
        window_values = parsed_values[start:end]
        completed_ops = count_completed_ops(window_values)

        for group_name in BUFFER_GROUPS:
            ops = completed_ops[group_name]
            results[group_name].append(
                {
                    "time": window_index,
                    "completed_ops": ops,
                    "throughput_gbps": throughput_to_gbps(ops),
                }
            )

    for group_name, rows in results.items():
        output_path = os.path.join(output_dir, f"{group_name}_throughput.csv")
        pd.DataFrame(rows, columns=["time", "completed_ops", "throughput_gbps"]).to_csv(
            output_path, index=False
        )
        print(f"saved {group_name} throughput to {output_path}")


def main():
    parser = argparse.ArgumentParser(description="Calculate buffer throughput from ILA CSV.")
    parser.add_argument("-i", "--input", required=True, help="input CSV file path")
    parser.add_argument("-o", "--output", required=True, help="output directory path")

    args = parser.parse_args()

    try:
        process_csv(args.input, args.output)
    except Exception as exc:
        print(f"Error: {exc}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
