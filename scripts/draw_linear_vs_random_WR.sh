python advanced_plot.py \
    --plot "summary_W-linear.csv:WR_CMD:W_Linear_WR" \
    --plot "summary_W-random.csv:WR_CMD:W_Random_WR" \
    --type bar \
    --title "Linear vs Random Write Access WR CMD over Different Segment Size" \
    --ylabel "Write Commands Issued" \
    --output "res/W_linear_random_wr.png"