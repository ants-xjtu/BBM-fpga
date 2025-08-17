#!/bin/bash

python draw.py switch_core_256k_16k_4p.csv \
    -x "Sample in Buffer" \
    -y total_pd accepted_pd buffered_pd dropped_pd \
    -t "PD statistics with clk" \
    -xl "clk" \
    -yl "num" \
    -o "pd_statistics.png" 