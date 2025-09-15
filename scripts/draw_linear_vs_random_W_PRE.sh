python advanced_plot.py \
    --plot "summary_W-linear.csv:PRECHARGE_CMD:W_Linear_PRE" \
    --plot "summary_W-random.csv:PRECHARGE_CMD:W_Random_PRE" \
    --type bar \
    --title "Linear vs Random Write Access PRE CMD over Different Segment Size" \
    --ylabel "Precharge Commands Issued" \
    --output "res/W_linear_random_pre.png"