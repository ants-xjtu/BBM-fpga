import pandas as pd
import re
import os
import argparse

def ensure_dir_exists(path: str):
    """确保输出目录存在"""
    parent = os.path.dirname(path)
    if parent and not os.path.exists(parent):
        print(f"[INFO] 创建输出目录: {parent}")
        os.makedirs(parent, exist_ok=True)


def strip_brackets(col: str) -> str:
    """
    去掉 [] 的内容，例如:
    - data[3]        → data
    - header.len[10] → header.len
    """
    return re.sub(r"\[.*?\]", "", col)


def _read_ila(input_csv):
    print(f"[INFO] 读取 ILA 原始文件: {input_csv}")
    # Preserve digit-only hexadecimal values when loading the shared trace.
    df = pd.read_csv(input_csv, low_memory=False, dtype=str)
    df.columns = [strip_brackets(col) for col in df.columns]
    return df[df.iloc[:, 0].str.upper() != "RADIX"].reset_index(drop=True)


def process_ila_prefix_extract(
    input_csv,
    output_csv="extracted.csv",
    prefixes=None,
    convert_hex=True
):
    if prefixes is None or len(prefixes) == 0:
        raise ValueError("必须指定 prefix 列名前缀列表")
    df = _read_ila(input_csv)
    ensure_dir_exists(output_csv)
    _write_table(df, output_csv, prefixes, convert_hex)


def _write_table(df, output_csv, prefixes, convert_hex):
    columns = df.columns.str.startswith(tuple(prefixes))
    if not any(col != "Sample in Buffer" for col in df.columns[columns]):
        print(f"[INFO] 没有匹配的有效信号，跳过 {output_csv}")
        return
    sub_df = df.loc[:, columns].copy()

    def convert_hex_value(value):
        if pd.isna(value):
            return value

        text = str(value).strip()
        if text.lower().startswith("0x"):
            text = text[2:]
        if text and all(ch in "0123456789abcdefABCDEF" for ch in text):
            return int(text, 16)
        return value

    if convert_hex:
        for col in sub_df.columns:
            if col != "Sample in Buffer":
                sub_df[col] = sub_df[col].apply(convert_hex_value)

    sub_df.to_csv(output_csv, index=False)
    print(f"[OK] 已导出匹配前缀的所有列到: {output_csv}")
    print(f"[INFO] 共导出列数: {len(sub_df.columns)}")
    print(f"[INFO] 是否进行16进制转换: {convert_hex}")

# -------------------------------
#            CLI 部分
# -------------------------------
if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="ILA CSV 前缀列提取工具")

    parser.add_argument(
        "-i", "--input",
        required=True,
        help="输入 ILA CSV 文件路径"
    )

    parser.add_argument(
        "-o", "--output",
        required=True,
        help="输入文件输出路径"
    )

    args = parser.parse_args()

    tables = {
        "port": ("port_tx", "cell_tx", "pd_tx"),
        "sram_voq_len": ("sram_voq_len",),
        "dram_voq_len": ("dram_voq_len",),
        "voq_len": ("voq_len",),
        "voq_state": ("voq_state",),
        "dropped_pkts": ("dropped_pkt",),
        "tm_dropped_pkts": ("total_dropped_pkt",),
        "sram_buffer_usage": ("sram_usage",),
        "dram_buffer_usage": ("dram_usage",),
        "wbuffer_usage": ("wbuffer_usage",),
        "buffer_throughput": ("buffer_throughput",),
    }
    df = _read_ila(args.input)
    os.makedirs(args.output, exist_ok=True)
    for name, prefixes in tables.items():
        _write_table(df, os.path.join(args.output, name + ".csv"),
                     ("Sample in Buffer", *prefixes), convert_hex=name != "buffer_throughput")
