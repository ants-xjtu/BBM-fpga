#!/bin/bash

python draw.py switch_core_256k_16k_4p.csv \
    -x "Sample in Buffer" \
    -y pd_global_queue_len_0 pd_global_queue_len_1 pd_global_queue_len_2 pd_global_queue_len_3 \
    -t "PD Queue Len with clk" \
    -xl "clk" \
    -yl "num" \
    -o "pd_fifo.png" 