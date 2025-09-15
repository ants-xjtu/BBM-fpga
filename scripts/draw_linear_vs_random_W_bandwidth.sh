python advanced_plot.py \
    --plot "summary_W-linear.csv:Overall:W_Linear" \
    --plot "summary_W-random.csv:Overall:W_Random" \
    --type line \
    --title "Linear vs Random Write Access Bandwidth over Different Segment Size" \
    --ylabel "Bandwidth (GBps)" \
    --output "res/W_linear_random_band.png"