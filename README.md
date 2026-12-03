# Olist-Late-Delivery-Analysis

## Introduction

This project analyzes how delivery performance affects customer satisfaction, specifically customer review scores, on Olist, a Brazilian e-commerce marketplace. It focuses on the following key questions:
1. Do late deliveries lead to lower review scores, and is the difference statistically significant?
2. Does satisfaction keep dropping as lateness increases?
3. Which stage of delivery (approval, handling, or carrier transit) drives late orders?
4. Which states have the highest late rates, and why?
5. Is lateness concentrated among a few problem sellers, or is it widespread?


## Key Findings

- **Late deliveries receive much lower reviews.** Late orders average 2.27 stars vs 4.29 for on-time orders. A t-test confirms the gap is not due to chance (p < 0.001).
- **The more late the order, the worse the score.** Average rating drops from 4.29 (on time) to 3.29 (1-3 days late), 2.10 (4-7 days), and about 1.7 (8+ days).
- **Transit is the main source of delay.** Late orders spend about 27.9 days in transit (carrier to customer) vs 8.0 for on-time orders. The time it takes for approval and handling differ much less.
- **RJ and BA have the worst late rates among large states (3000+ orders).** About 12% of orders are late in both, vs 4.5% in SP. Transit takes about 12 days in RJ and 16 days in BA, vs 5.6 in SP.
- **Cross-state shipping is a big factor.** Orders shipped across states take about 7 more days in transit (11.9 vs 4.8) and are late almost twice as often (8.1% vs 4.5%). SP could have been a confounder, since most same-state orders are SP, but excluding SP made the gap slightly bigger (8.9% vs 3.4%).
- **Late orders are spread across many sellers, not a few bad ones.** Among sellers with 30+ orders, the worst group (20%+ late rate) is only 13 sellers and under 3% of late orders.

## Recommendations

- Move inventory closer to RJ and BA, and any other long distance routes.
- Set more realistic delivery estimates for long distance states.
- Send a delay notice and coupon before an order goes late.

## Limitations

- This shows correlation, not proven cause and effect.
- Only delivered orders with reviews are included.
- Sellers with less than 30 orders were left out of the seller analysis (about 16% of late orders).

## Tools

- SQL (SQLite) for data cleaning, joins, and views
- Python (pandas, matplotlib, scipy) for analysis, charts, and the significance test

## Files
- olist_analysis.sql: SQL queries
- olist_analysis.ipynb: Python analysis and charts
