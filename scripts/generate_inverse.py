#!/usr/bin/env python3
"""Generate the 128-entry BBM step lookup table used by the RTL."""

from pathlib import Path


def main():
    size = 128
    update_threshold_cells = 128
    factor = 4
    max_step = 255
    values = []

    for address in range(size):
        # Address 0 represents the lambda <= mu boundary, which ns-3 shapes
        # to diff=1. Positive differences use their value as the address.
        diff = max(address, 1)
        step = (update_threshold_cells << factor) // diff
        values.append(min(step, max_step))

    assert values[0] == 255
    assert values[1] == 255
    assert values[8] == 255
    assert values[9] == 227
    assert values[16] == 128
    assert values[127] == 16

    repo_root = Path(__file__).resolve().parents[1]
    output_path = repo_root / "fpga" / "bbm_step.mem"
    output_path.write_text(
        "\n".join(format(value, "02x") for value in values) + "\n",
        encoding="ascii",
    )

    print(f"Generated {output_path} with {size} 8-bit entries.")

if __name__ == "__main__":
    main()
