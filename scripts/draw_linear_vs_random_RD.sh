python advanced_plot.py \
    --plot "summary_R-linear.csv:RD_CMD:R_Linear_RD" \
    --plot "summary_R-random.csv:RD_CMD:R_Random_RD" \
    --type bar \
    --title "Linear vs Random Read Access RD CMD over Different Segment Size" \
    --ylabel "Read Commands Issued" \
    --output "res/R_linear_random_rd.png"