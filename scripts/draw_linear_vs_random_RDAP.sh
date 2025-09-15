python advanced_plot.py \
    --plot "summary_R-linear.csv:RD_AP_CMD:R_Linear_RDAP" \
    --plot "summary_R-random.csv:RD_AP_CMD:R_Random_RDAP" \
    --type bar \
    --title "Linear vs Random Read Access RDAP CMD over Different Segment Size" \
    --ylabel "Read Auto Precharge Commands Issued" \
    --output "res/R_linear_random_rdap.png"