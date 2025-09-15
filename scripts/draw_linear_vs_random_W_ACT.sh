python advanced_plot.py \
    --plot "summary_W-linear.csv:ACT_CMD:W_Linear_ACT" \
    --plot "summary_W-random.csv:ACT_CMD:W_Random_ACT" \
    --type bar \
    --title "Linear vs Random Write Access ACT CMD over Different Segment Size" \
    --ylabel "ACT Commands Issued" \
    --output "res/W_linear_random_act.png"