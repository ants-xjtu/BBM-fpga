python advanced_plot.py \
    --plot "summary_R-linear.csv:PRECHARGE_CMD:R_Linear_PRE" \
    --plot "summary_R-random.csv:PRECHARGE_CMD:R_Random_PRE" \
    --type bar \
    --title "Linear vs Random Read Access PRE CMD over Different Segment Size" \
    --ylabel "Precharge Commands Issued" \
    --output "res/R_linear_random_pre.png"