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


def process_ila_prefix_extract(
    input_csv,
    output_csv="extracted.csv",
    prefixes=None,
    convert_hex=True
):
    if prefixes is None or len(prefixes) == 0:
        raise ValueError("必须指定 prefix 列名前缀列表")

    print(f"[INFO] 读取 ILA 原始文件: {input_csv}")
    # Merged files already have their RADIX row removed. Read every data row,
    # while preserving hex strings so digit-only values keep their radix.
    df = pd.read_csv(input_csv, low_memory=False, dtype=str)

    # --------------------------------------------------------
    # 1. 去掉包含 “RADIX” 的那行
    # --------------------------------------------------------
    df = df[df.iloc[:, 0].str.upper() != "RADIX"].reset_index(drop=True)

    # 原始列名
    original_columns = df.columns.tolist()

    # --------------------------------------------------------
    # 2. 根据前缀筛选列
    # --------------------------------------------------------
    selected_cols = []
    for col in original_columns:
        col_no_bracket = strip_brackets(col)
        for prefix in prefixes:
            if col_no_bracket.startswith(prefix):
                selected_cols.append(col)
                break

    if not any(strip_brackets(col) != "Sample in Buffer" for col in selected_cols):
        print(f"[INFO] 没有匹配的有效信号，跳过 {output_csv}")
        return

    # 选取列
    sub_df = df[selected_cols].copy()

    # --------------------------------------------------------
    # 3. 清洗列名（去掉 [x]）
    # --------------------------------------------------------
    cleaned_cols = [strip_brackets(c) for c in selected_cols]
    sub_df.columns = cleaned_cols

    def convert_hex_value(value):
        if pd.isna(value):
            return value

        text = str(value).strip()
        if text.lower().startswith("0x"):
            text = text[2:]
        if text and all(ch in "0123456789abcdefABCDEF" for ch in text):
            return int(text, 16)
        return value

    # --------------------------------------------------------
    # 4. 按需转换 16 进制字符串
    # --------------------------------------------------------
    if convert_hex:
        for col in cleaned_cols:
            if col != "Sample in Buffer":
                sub_df[col] = sub_df[col].apply(convert_hex_value)

    # -------- 自动创建输出目录 ----------
    ensure_dir_exists(output_csv)

    # --------------------------------------------------------
    # 5. 导出 CSV
    # --------------------------------------------------------
    sub_df.to_csv(output_csv, index=False)
    print(f"[OK] 已导出匹配前缀的所有列到: {output_csv}")
    print(f"[INFO] 共导出列数: {len(cleaned_cols)}")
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

    # port tx data
    print("start processing port tx data...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/port.csv",
        prefixes=["Sample in Buffer", "port_tx", "cell_tx", "pd_tx"]
    )

    # sram voq data
    print("start processing sram voq data...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/sram_voq_len.csv",
        prefixes=["Sample in Buffer", "sram_voq_len"]
    )

    # dram voq data
    print("start processing dram voq data...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/dram_voq_len.csv",
        prefixes=["Sample in Buffer", "dram_voq_len"]
    )

    # voq data
    print("start processing voq data...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/voq_len.csv",
        prefixes=["Sample in Buffer", "voq_len"]
    )

    # voq state
    print("start processing voq state...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/voq_state.csv",
        prefixes=["Sample in Buffer", "voq_state"]
    )

    # dropped pkts per voq
    print("start processing dropped pkts...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/dropped_pkts.csv",
        prefixes=["Sample in Buffer", "dropped_pkt"]
    )

    # global packet statistics
    print("start processing packet statistics...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/tm_dropped_pkts.csv",
        prefixes=["Sample in Buffer", "total_dropped_pkt"]
    )

    # global buffer statistics
    print("start processing sram buffer statistics...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/sram_buffer_usage.csv",
        prefixes=["Sample in Buffer", "sram_usage"]
    )

    print("start processing dram buffer statistics...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/dram_buffer_usage.csv",
        prefixes=["Sample in Buffer", "dram_usage"]
    )

    # write buffer statistics
    print("start processing write wbuffer statistics...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/wbuffer_usage.csv",
        prefixes=["Sample in Buffer", "wbuffer_usage"]
    )

    # buffer throughput
    print("start processing buffer throughtput...")
    process_ila_prefix_extract(
        input_csv=args.input,
        output_csv=f"{args.output}/buffer_throughput.csv",
        prefixes=["Sample in Buffer", "buffer_throughput"],
        convert_hex=False
    )


