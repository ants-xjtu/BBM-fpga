"""Decode the named signals emitted by merge.py into the selected plot tables."""

import argparse
from pathlib import Path

import pandas as pd


TABLES = {
    "port": ("cell_tx", "port_tx"),
    "tm_dropped_pkts": ("total_dropped_pkt",),
    "sram_buffer_usage": ("sram_usage",),
    "dram_buffer_usage": ("dram_usage",),
    "buffer_throughput": ("buffer_throughput",),
    **{key: tuple(f"{key}_{port}" for port in range(8))
       for key in ("sram_voq_len", "dram_voq_len", "voq_len", "voq_state")},
}


def decode(source, destination):
    # The packed throughput word stays hexadecimal for buffer_throughput.py.
    frame = pd.read_csv(source, dtype=str)
    destination.mkdir(parents=True, exist_ok=True)
    for table, signals in TABLES.items():
        columns = [signal for signal in signals if signal in frame]
        if not columns:
            continue
        data = frame[["Sample in Buffer", *columns]].copy()
        if table != "buffer_throughput":
            for column in columns:
                data[column] = data[column].map(lambda value: int(value, 16))
        data.to_csv(destination / f"{table}.csv", index=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-i", "--input", required=True, type=Path)
    parser.add_argument("-o", "--output", required=True, type=Path)
    args = parser.parse_args()
    decode(args.input, args.output)
