python advanced_plot.py \
    --plot "summary_R-linear.csv:Overall:R_Linear" \
    --plot "summary_R-random.csv:Overall:R_Random" \
    --type line \
    --title "Linear vs Random Read Access Bandwidth over Different Segment Size" \
    --ylabel "Bandwidth (GBps)" \
    --output "res/R_linear_random_band.png"