python advanced_plot.py \
    --plot "summary_R-linear.csv:ACT_CMD:R_Linear_ACT" \
    --plot "summary_R-random.csv:ACT_CMD:R_Random_ACT" \
    --type bar \
    --title "Linear vs Random Read Access ACT CMD over Different Segment Size" \
    --ylabel "ACT Commands Issued" \
    --output "res/R_linear_random_act.png"