python advanced_plot.py \
    --plot "summary_W-linear.csv:WR_AP_CMD:W_Linear_WRAP" \
    --plot "summary_W-random.csv:WR_AP_CMD:W_Random_WRAP" \
    --type bar \
    --title "Linear vs Random Write Access WRAP CMD over Different Segment Size" \
    --ylabel "Write Auto Precharge Commands Issued" \
    --output "res/W_linear_random_wrap.png"