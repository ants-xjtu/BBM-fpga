#!/bin/bash

python draw.py switch_core_256k_16k_4p.csv \
    -x "Sample in Buffer" \
    -y cell_valid_out pd_valid_out \
    -t "port txmit info with clk" \
    -xl "clk" \
    -yl "port txmit" \
    -o "port_txmit.png" 