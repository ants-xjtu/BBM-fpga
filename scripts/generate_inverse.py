#!/usr/bin/env python3
"""
生成 inverse.coe 文件，用于 Xilinx Block Memory Generator 初始化。
该表实现：对于地址 i（0~255），输出 round(255 / i)（i = 0 时输出 0），
结果饱和到 0~255。
"""

def main():
    # 表大小：256
    size = 256
    values = []
    
    for i in range(size):
        if i == 0:
            val = 0
        else:
            val = int(round(255.0 / i))
        values.append(val)
    
    # 写入 .coe 文件
    coe_filename = "inverse.coe"
    with open(coe_filename, "w") as f:
        f.write("memory_initialization_radix=16;\n")
        f.write("memory_initialization_vector=\n")
        # 将数值列表转换为逗号分隔的字符串，最后加分号
        f.write(",\n".join(format(v, '02x') for v in values))
        f.write(";\n")
    
    print(f"已生成 {coe_filename}，包含 {size} 个 8 位数据。")

if __name__ == "__main__":
    main()