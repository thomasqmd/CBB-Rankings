# Can the model beat the sportsbooks?

The model predicts a margin and a total for every game, and the sportsbooks post a spread and an over/under for the same games, so the natural question is whether betting the model's side of the line would have made money. Since 2023-24, ESPN's odds feed has each book's opening and closing line along with the price, which lets me bet $1 a game at the actual price compared to assuming −110. That covers 18,972 games, from November 6, 2023 to December 11, 2026.

The answer is no, sort of. Against the opening spread the model is within noise of breaking even; it won 52.9% of its bets when the prices needed 52.6%, a return of +0.6% (95% interval −0.7% to +2.0%). The same goes for the closing spread, at −1.3% (−2.7% to +0.0%). Against the opening total and the closing total it loses money, from 1.6% to 5.7% of every dollar bet. The closing lines are harder to beat than the opening ones, which is what we would expect, since the books move toward the money and the news between the open and the tip.

![](19_book_lines.png)

*Betting the model's side of the opening spread ends at +$117 after 18,847 games, compared to −$248 against the closing spread; the totals lose $295 at the open and $1,077 at the close. One bet a game, at DraftKings when ESPN carries it and otherwise ESPN BET, paid at that book's price. Each panel has its own scale.*

| Market | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Spread | Open | 18,847 | 9,903–8,826–118 | 52.9% | 52.6% | $117.40 | +0.6% | −0.7% to +2.0% | +0.9% |
| Spread | Close | 18,957 | 9,770–9,097–90 | 51.8% | 52.5% | −$248.24 | −1.3% | −2.7% to +0.0% | −1.1% |
| Total | Open | 18,956 | 9,773–9,126–57 | 51.7% | 52.5% | −$295.42 | −1.6% | −2.9% to −0.2% | −1.3% |
| Total | Close | 18,961 | 9,347–9,558–56 | 49.4% | 52.4% | −$1,076.98 | −5.7% | −7.0% to −4.3% | −5.6% |

## The model is about as accurate as the opening spread, and the closing spread beats both

How close does the model actually get? On the same 18,821 games, it misses the final margin by 8.98 points on average, compared to 8.97 for the opening spread and 8.90 for the closing spread. The opening spread is 0.006 points better, a difference I can't tell apart from zero; the closing spread is better than both. Totals are further off; the model misses by 13.26 points compared to 13.17 for the opening total and 12.99 for the closing one, which is why the over/under bets lose more.

| Market | Games | Model | Opening line | Closing line | Model minus opening line | Model closer than the open |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| Spread | 18,821 | 8.98 | 8.97 | 8.90 | 0.006 (se 0.015) | 50.2% |
| Total | 18,951 | 13.26 | 13.17 | 12.99 | 0.097 (se 0.021) | 49.0% |

*Mean absolute error against the final margin or total, in points, on the games with both lines at the book used above.*

## After the open, the lines tend to move toward the model

I think this is the most interesting part. Between the open and the close, the spread moved toward the side the model took in 46% of games and away from it in 25%, an average of 0.43 points in the model's favor; the total moved toward it in 51% and away in 32%. So the market often comes around to the model by tip-off, which suggests it sees something the opening line doesn't; however, some of this is timing, which I can't fully separate, since a same-day fit can use the previous night's results and an opening line posted the day before may not reflect them.

| Market | Bets | Toward the model | No move | Away from the model | Average move (points) |
| :--- | ---: | ---: | ---: | ---: | ---: |
| Spread | 18,841 | 46.0% | 28.9% | 25.1% | 0.43 (se 0.01) |
| Total | 18,951 | 50.7% | 17.6% | 31.7% | 0.55 (se 0.02) |

The bets the market later moved toward returned +7.1% on spreads and +7.5% on totals, and the ones it moved away from −8.2% and −14.5%. That split uses the close, so it describes the bets after the fact and isn't something we could bet on.

| Market | Which way the line moved | Bets | Return at the open | 95% interval |
| :--- | :--- | ---: | ---: | ---: |
| Spread | Toward the model | 8,660 | +7.1% | +5.1% to +9.1% |
| Spread | No move | 5,445 | −1.9% | −4.4% to +0.6% |
| Spread | Away from the model | 4,736 | −8.2% | −10.9% to −5.5% |
| Total | Toward the model | 9,616 | +7.5% | +5.7% to +9.4% |
| Total | No move | 3,328 | −4.5% | −7.8% to −1.3% |
| Total | Away from the model | 6,007 | −14.5% | −16.9% to −12.0% |

## No single season is clearly ahead or behind against the opening spread

Season by season, the return against the opening spread was +1.5%, −0.9%, +1.3%, and +0.4% for 2023-24, 2024-25, 2025-26, and 2026-27. With five or six thousand games a season, each interval is still about five points wide, so no single season says much on its own.

### Spreads

| Season | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2023-24 | Open | 5,723 | 2,982–2,623–118 | 53.2% | 52.4% | $85.01 | +1.5% | −1.0% to +3.9% | +1.5% |
| 2023-24 | Close | 5,723 | 2,961–2,672–90 | 52.6% | 52.4% | $18.50 | +0.3% | −2.1% to +2.8% | +0.3% |
| 2024-25 | Open | 5,714 | 2,985–2,729–0 | 52.2% | 52.7% | −$48.75 | −0.9% | −3.3% to +1.6% | −0.3% |
| 2024-25 | Close | 5,762 | 2,984–2,778–0 | 51.8% | 52.5% | −$76.20 | −1.3% | −3.8% to +1.1% | −1.1% |
| 2025-26 | Open | 5,709 | 3,039–2,670–0 | 53.2% | 52.6% | $74.29 | +1.3% | −1.2% to +3.8% | +1.6% |
| 2025-26 | Close | 5,742 | 2,970–2,772–0 | 51.7% | 52.6% | −$88.57 | −1.5% | −4.0% to +0.9% | −1.3% |
| 2026-27 | Open | 1,701 | 897–804–0 | 52.7% | 52.5% | $6.85 | +0.4% | −4.1% to +4.9% | +0.7% |
| 2026-27 | Close | 1,730 | 855–875–0 | 49.4% | 52.5% | −$101.97 | −5.9% | −10.4% to −1.4% | −5.6% |

### Totals

| Season | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2023-24 | Open | 5,721 | 2,916–2,748–57 | 51.5% | 52.4% | −$103.34 | −1.8% | −4.3% to +0.7% | −1.7% |
| 2023-24 | Close | 5,721 | 2,793–2,872–56 | 49.3% | 52.4% | −$336.58 | −5.9% | −8.3% to −3.4% | −5.8% |
| 2024-25 | Open | 5,758 | 2,953–2,805–0 | 51.3% | 52.7% | −$160.73 | −2.8% | −5.2% to −0.3% | −2.1% |
| 2024-25 | Close | 5,762 | 2,851–2,911–0 | 49.5% | 52.4% | −$326.91 | −5.7% | −8.1% to −3.2% | −5.5% |
| 2025-26 | Open | 5,749 | 3,020–2,729–0 | 52.5% | 52.4% | $10.14 | +0.2% | −2.3% to +2.6% | +0.3% |
| 2025-26 | Close | 5,748 | 2,816–2,932–0 | 49.0% | 52.4% | −$375.69 | −6.5% | −9.0% to −4.1% | −6.5% |
| 2026-27 | Open | 1,728 | 884–844–0 | 51.2% | 52.4% | −$41.49 | −2.4% | −6.9% to +2.1% | −2.3% |
| 2026-27 | Close | 1,730 | 887–843–0 | 51.3% | 52.4% | −$37.80 | −2.2% | −6.7% to +2.3% | −2.1% |

## The model leans to the underdog on 56% of spreads and the over on 69% of totals

Does the side it takes make a difference? Here are the results split by home and away and by favorite and underdog for spreads, and by over and under for totals.

| Pick | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Spread, away | Open | 9,304 | 4,894–4,353–57 | 52.9% | 52.6% | $65.05 | +0.7% | −1.2% to +2.6% | +1.0% |
| Spread, away | Close | 9,780 | 5,074–4,651–55 | 52.2% | 52.5% | −$51.32 | −0.5% | −2.4% to +1.4% | −0.4% |
| Spread, home | Open | 9,543 | 5,009–4,473–61 | 52.8% | 52.6% | $52.35 | +0.5% | −1.4% to +2.5% | +0.8% |
| Spread, home | Close | 9,177 | 4,696–4,446–35 | 51.4% | 52.5% | −$196.92 | −2.1% | −4.1% to −0.2% | −1.9% |
| Spread, favorite | Open | 8,156 | 4,301–3,799–56 | 53.1% | 52.4% | $109.71 | +1.3% | −0.7% to +3.4% | +1.4% |
| Spread, favorite | Close | 7,501 | 3,833–3,631–37 | 51.4% | 52.5% | −$158.83 | −2.1% | −4.3% to +0.0% | −2.0% |
| Spread, underdog | Open | 10,556 | 5,525–4,969–62 | 52.6% | 52.7% | −$4.28 | −0.0% | −1.8% to +1.8% | +0.5% |
| Spread, underdog | Close | 11,441 | 5,928–5,460–53 | 52.1% | 52.5% | −$91.46 | −0.8% | −2.5% to +0.9% | −0.6% |
| Total, over | Open | 13,115 | 6,732–6,343–40 | 51.5% | 52.5% | −$260.57 | −2.0% | −3.6% to −0.4% | −1.7% |
| Total, over | Close | 12,758 | 6,310–6,416–32 | 49.6% | 52.4% | −$692.86 | −5.4% | −7.1% to −3.8% | −5.3% |
| Total, under | Open | 5,841 | 3,041–2,783–17 | 52.2% | 52.5% | −$34.84 | −0.6% | −3.0% to +1.8% | −0.3% |
| Total, under | Close | 6,203 | 3,037–3,142–24 | 49.2% | 52.4% | −$384.12 | −6.2% | −8.6% to −3.8% | −6.1% |

## The size of the disagreement made no steady difference

Does a bigger disagreement with the book pay more? The gap is how far the model's number was from the book's, in points. For spreads at the open, the return by the size of the gap was −1.0%, +4.2%, +7.4%, and −2.4%, for gaps of 0-2, 2-4, 4-6, and 6+ points.

### Spreads

| Gap (points) | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0-2 | Open | 13,317 | 6,869–6,356–92 | 51.9% | 52.5% | −$128.16 | −1.0% | −2.6% to +0.7% | −0.8% |
| 0-2 | Close | 13,288 | 6,808–6,413–67 | 51.5% | 52.4% | −$235.31 | −1.8% | −3.4% to −0.2% | −1.7% |
| 2-4 | Open | 4,563 | 2,489–2,048–26 | 54.9% | 52.7% | $192.53 | +4.2% | +1.5% to +7.0% | +4.7% |
| 2-4 | Close | 4,626 | 2,404–2,205–17 | 52.2% | 52.6% | −$38.51 | −0.8% | −3.6% to +1.9% | −0.4% |
| 4-6 | Open | 782 | 444–338–0 | 56.8% | 52.9% | $57.50 | +7.4% | +0.8% to +13.9% | +8.4% |
| 4-6 | Close | 840 | 464–372–4 | 55.5% | 52.5% | $47.62 | +5.7% | −0.7% to +12.1% | +5.9% |
| 6+ | Open | 185 | 101–84–0 | 54.6% | 56.1% | −$4.47 | −2.4% | −15.6% to +10.7% | +4.2% |
| 6+ | Close | 203 | 94–107–2 | 46.8% | 52.5% | −$22.03 | −10.9% | −23.9% to +2.2% | −10.6% |

### Totals

| Gap (points) | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0-2 | Open | 9,943 | 5,059–4,852–32 | 51.0% | 52.4% | −$259.84 | −2.6% | −4.5% to −0.7% | −2.5% |
| 0-2 | Close | 9,400 | 4,594–4,776–30 | 49.0% | 52.4% | −$602.22 | −6.4% | −8.3% to −4.5% | −6.4% |
| 2-4 | Open | 5,996 | 3,083–2,895–18 | 51.6% | 52.5% | −$104.50 | −1.7% | −4.2% to +0.7% | −1.5% |
| 2-4 | Close | 5,871 | 2,954–2,898–19 | 50.5% | 52.4% | −$220.41 | −3.8% | −6.2% to −1.3% | −3.6% |
| 4-6 | Open | 2,187 | 1,189–991–7 | 54.5% | 52.6% | $77.91 | +3.6% | −0.4% to +7.5% | +4.1% |
| 4-6 | Close | 2,460 | 1,193–1,261–6 | 48.6% | 52.5% | −$179.43 | −7.3% | −11.1% to −3.5% | −7.2% |
| 6+ | Open | 830 | 442–388–0 | 53.3% | 53.9% | −$8.99 | −1.1% | −7.4% to +5.3% | +1.7% |
| 6+ | Close | 1,230 | 606–623–1 | 49.3% | 52.5% | −$74.92 | −6.1% | −11.4% to −0.8% | −5.9% |

## Against the opening spread, the model did better in November and December than from January on

Early in the season the model leans more on its preseason prior, so I split the games there. Against the opening spread it returned +0.9% in November and December and +0.4% from January on.

### Spreads

| Period | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| January–April | Open | 10,716 | 5,619–5,019–78 | 52.8% | 52.6% | $47.99 | +0.4% | −1.3% to +2.2% | +0.8% |
| January–April | Close | 10,730 | 5,538–5,137–55 | 51.9% | 52.5% | −$126.29 | −1.2% | −3.0% to +0.6% | −1.0% |
| November–December | Open | 8,131 | 4,284–3,807–40 | 52.9% | 52.5% | $69.41 | +0.9% | −1.2% to +2.9% | +1.1% |
| November–December | Close | 8,227 | 4,232–3,960–35 | 51.7% | 52.5% | −$121.96 | −1.5% | −3.5% to +0.6% | −1.4% |

### Totals

| Period | Line | Bets | W–L–P | Win % | Break-even | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| January–April | Open | 10,731 | 5,522–5,173–36 | 51.6% | 52.5% | −$173.36 | −1.6% | −3.4% to +0.2% | −1.4% |
| January–April | Close | 10,730 | 5,230–5,473–27 | 48.9% | 52.4% | −$731.77 | −6.8% | −8.6% to −5.0% | −6.7% |
| November–December | Open | 8,225 | 4,251–3,953–21 | 51.8% | 52.6% | −$122.06 | −1.5% | −3.5% to +0.6% | −1.1% |
| November–December | Close | 8,231 | 4,117–4,085–29 | 50.2% | 52.4% | −$345.21 | −4.2% | −6.3% to −2.1% | −4.2% |

## Book by book, where the price makes a difference

Most of this is 2023-24, the only season ESPN carried more than one or two books. The hold, the book's margin built into its two prices, ranges from 4.7% to 8.4%, and the books with the highest, Betfair Sportsbook and Caesars Sportsbook (Tennessee), cost the most; their return at −110 is close to everyone else's.

### Spreads

| Book | Line | Bets | W–L–P | Win % | Break-even | Hold | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| ESPN BET | Open | 12,246 | 6,395–5,851–0 | 52.2% | 52.7% | 4.7% | −$93.57 | −0.8% | −2.4% to +0.9% | −0.3% |
| ESPN BET | Close | 12,322 | 6,405–5,917–0 | 52.0% | 52.5% | 4.7% | −$115.50 | −0.9% | −2.6% to +0.7% | −0.8% |
| DraftKings | Open | 11,745 | 6,225–5,404–116 | 53.5% | 52.5% | 4.7% | $231.42 | +2.0% | +0.3% to +3.7% | +2.2% |
| DraftKings | Close | 11,813 | 6,087–5,638–88 | 51.9% | 52.5% | 4.7% | −$123.05 | −1.0% | −2.8% to +0.7% | −0.9% |
| Unibet | Open | 5,643 | 2,933–2,656–54 | 52.5% | 53.1% | 6.1% | −$68.94 | −1.2% | −3.7% to +1.2% | +0.2% |
| Unibet | Close | 5,649 | 2,967–2,676–6 | 52.6% | 53.4% | 6.0% | −$77.01 | −1.4% | −3.8% to +1.1% | +0.4% |
| Caesars Sportsbook (Colorado) | Open | 5,604 | 2,881–2,612–111 | 52.4% | 52.4% | 4.8% | $6.43 | +0.1% | −2.4% to +2.6% | +0.1% |
| Caesars Sportsbook (Colorado) | Close | 5,613 | 2,888–2,613–112 | 52.5% | 52.4% | 4.7% | $12.53 | +0.2% | −2.2% to +2.7% | +0.2% |
| Caesars Sportsbook (Tennessee) | Open | 5,602 | 2,882–2,613–107 | 52.4% | 53.9% | 7.7% | −$145.16 | −2.6% | −5.0% to −0.2% | +0.1% |
| Caesars Sportsbook (Tennessee) | Close | 5,611 | 2,900–2,599–112 | 52.7% | 52.6% | 5.1% | $17.86 | +0.3% | −2.1% to +2.8% | +0.7% |
| Titanbets | Open | 5,401 | 2,797–2,493–111 | 52.9% | 52.4% | 4.7% | $52.22 | +1.0% | −1.6% to +3.5% | +0.9% |
| Titanbets | Close | 5,409 | 2,787–2,514–108 | 52.6% | 52.4% | 4.7% | $21.07 | +0.4% | −2.1% to +2.9% | +0.4% |
| Caesars Sportsbook (New Jersey) | Open | 5,375 | 2,753–2,513–109 | 52.3% | 52.4% | 4.8% | −$11.31 | −0.2% | −2.7% to +2.3% | −0.2% |
| Caesars Sportsbook (New Jersey) | Close | 5,383 | 2,786–2,487–110 | 52.8% | 52.4% | 4.7% | $45.10 | +0.8% | −1.7% to +3.4% | +0.8% |
| MGM | Open | 5,314 | 2,767–2,547–0 | 52.1% | 52.5% | 4.7% | −$40.29 | −0.8% | −3.3% to +1.8% | −0.6% |
| MGM | Close | 5,315 | 2,799–2,516–0 | 52.7% | 52.5% | 4.7% | $20.78 | +0.4% | −2.2% to +3.0% | +0.5% |
| SugarHouse | Open | 5,132 | 2,642–2,390–100 | 52.5% | 52.4% | 4.8% | $11.62 | +0.2% | −2.4% to +2.8% | +0.2% |
| SugarHouse | Close | 5,138 | 2,674–2,406–58 | 52.6% | 52.5% | 4.8% | $15.54 | +0.3% | −2.3% to +2.9% | +0.5% |
| Betfair Sportsbook | Open | 4,451 | 2,343–2,108–0 | 52.6% | 54.5% | 8.4% | −$149.34 | −3.4% | −6.1% to −0.7% | +0.5% |
| Betfair Sportsbook | Close | 4,456 | 2,355–2,101–0 | 52.9% | 54.4% | 8.4% | −$127.10 | −2.9% | −5.6% to −0.2% | +0.9% |
| PointsBet | Open | 1,580 | 843–712–25 | 54.2% | 52.6% | 5.1% | $48.39 | +3.1% | −1.6% to +7.7% | +3.4% |
| PointsBet | Close | 1,586 | 822–735–29 | 52.8% | 52.6% | 5.2% | $5.10 | +0.3% | −4.3% to +4.9% | +0.8% |

### Totals

| Book | Line | Bets | W–L–P | Win % | Break-even | Hold | Profit | Return | 95% interval | Return at −110 |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| ESPN BET | Open | 12,320 | 6,350–5,970–0 | 51.5% | 52.7% | 4.7% | −$276.85 | −2.2% | −3.9% to −0.6% | −1.6% |
| ESPN BET | Close | 12,324 | 6,111–6,213–0 | 49.6% | 52.4% | 4.7% | −$671.18 | −5.4% | −7.1% to −3.8% | −5.3% |
| DraftKings | Open | 11,836 | 6,101–5,678–57 | 51.8% | 52.4% | 4.7% | −$140.69 | −1.2% | −2.9% to +0.5% | −1.1% |
| DraftKings | Close | 11,833 | 5,821–5,956–56 | 49.4% | 52.4% | 4.7% | −$671.54 | −5.7% | −7.4% to −4.0% | −5.6% |
| Unibet | Open | 5,647 | 2,847–2,761–39 | 50.8% | 53.1% | 6.0% | −$248.17 | −4.4% | −6.8% to −1.9% | −3.1% |
| Unibet | Close | 5,648 | 2,809–2,836–3 | 49.8% | 53.4% | 6.0% | −$384.49 | −6.8% | −9.3% to −4.4% | −5.0% |
| Caesars Sportsbook (Colorado) | Open | 5,606 | 2,797–2,742–67 | 50.5% | 52.4% | 4.8% | −$199.60 | −3.6% | −6.0% to −1.1% | −3.6% |
| Caesars Sportsbook (Colorado) | Close | 5,609 | 2,729–2,807–73 | 49.3% | 52.3% | 4.8% | −$321.97 | −5.7% | −8.2% to −3.3% | −5.8% |
| Caesars Sportsbook (Tennessee) | Open | 5,599 | 2,796–2,741–62 | 50.5% | 53.9% | 7.8% | −$349.18 | −6.2% | −8.7% to −3.8% | −3.6% |
| Caesars Sportsbook (Tennessee) | Close | 5,607 | 2,735–2,796–76 | 49.4% | 52.9% | 5.9% | −$362.83 | −6.5% | −8.9% to −4.0% | −5.5% |
| Titanbets | Open | 5,407 | 2,737–2,607–63 | 51.2% | 52.4% | 4.7% | −$116.70 | −2.2% | −4.7% to +0.4% | −2.2% |
| Titanbets | Close | 5,407 | 2,623–2,713–71 | 49.2% | 52.4% | 4.7% | −$327.47 | −6.1% | −8.6% to −3.5% | −6.1% |
| Caesars Sportsbook (New Jersey) | Open | 5,373 | 2,686–2,626–61 | 50.6% | 52.4% | 4.8% | −$184.78 | −3.4% | −6.0% to −0.9% | −3.4% |
| Caesars Sportsbook (New Jersey) | Close | 5,380 | 2,647–2,661–72 | 49.9% | 52.3% | 4.8% | −$250.59 | −4.7% | −7.2% to −2.1% | −4.7% |
| MGM | Open | 5,313 | 2,652–2,661–0 | 49.9% | 52.4% | 4.7% | −$246.50 | −4.6% | −7.2% to −2.1% | −4.7% |
| MGM | Close | 5,314 | 2,604–2,710–0 | 49.0% | 52.4% | 4.7% | −$342.85 | −6.5% | −9.0% to −3.9% | −6.4% |
| SugarHouse | Open | 5,137 | 2,574–2,501–62 | 50.7% | 52.4% | 4.8% | −$165.64 | −3.2% | −5.8% to −0.6% | −3.1% |
| SugarHouse | Close | 5,137 | 2,555–2,548–34 | 50.1% | 52.9% | 4.8% | −$277.10 | −5.4% | −8.0% to −2.8% | −4.4% |
| Betfair Sportsbook | Open | 4,456 | 2,295–2,161–0 | 51.5% | 54.5% | 8.6% | −$240.44 | −5.4% | −8.1% to −2.7% | −1.7% |
| Betfair Sportsbook | Close | 4,456 | 2,212–2,244–0 | 49.6% | 54.4% | 8.5% | −$391.82 | −8.8% | −11.5% to −6.1% | −5.2% |
| PointsBet | Open | 1,585 | 796–769–20 | 50.9% | 52.6% | 5.1% | −$50.62 | −3.2% | −7.8% to +1.5% | −2.9% |
| PointsBet | Close | 1,585 | 794–768–23 | 50.8% | 52.6% | 5.2% | −$52.65 | −3.3% | −8.0% to +1.3% | −2.9% |

## Where the numbers come from

Each bet is $1 on the model's side of the line, paid at the book's own price for that line, so a win at −115 pays $0.87 and a win at +105 pays $1.05; a push returns the stake. Break-even is the win rate those prices needed, and the return at −110 scores the same bets at a flat −110.

The lines come from ESPN's odds feed, which has each book's opening and closing line with prices from 2023-24 on; the open is the book's first line and the close its last before the game. The feed only carries ESPN's partner books, which were about ten in 2023-24, ESPN BET in 2024-25, ESPN BET and then DraftKings in 2025-26, and DraftKings this season. The combined tables use one bet a game, at DraftKings when the feed has it and otherwise ESPN BET: 2023-24, DraftKings 5,316, ESPN BET 365, Betfair Sportsbook 24, Caesars Sportsbook (Colorado) 13, MGM 3, PointsBet 1, and SugarHouse 1; 2024-25, ESPN BET 5,714; 2025-26, DraftKings 4,728 and ESPN BET 981; 2026-27, DraftKings 1,701.

Each game is predicted by the latest fit before it, which from 2023-24 on is a fit on the morning of the game, using the games before that day. Right now 99% of games have a same-day fit; the rest use the most recent one before them, a median of 1 day earlier.

I dropped a spread whose favorite is the mirror image of the closing line, which happens when ESPN quotes a neutral-court game from the wrong side, and a total more than 15 points from the closing total. I also left out accuscore, which is a projection service and not a book.

| Book | Line | Rows | Mirrored spreads | Odd totals |
| :--- | :--- | ---: | ---: | ---: |
| Betfair Sportsbook | Open | 4,458 | 5 | 2 |
| Betfair Sportsbook | Close | 4,458 | 0 | 2 |
| Caesars Sportsbook (Colorado) | Open | 5,613 | 9 | 5 |
| Caesars Sportsbook (Colorado) | Close | 5,613 | 0 | 2 |
| Caesars Sportsbook (New Jersey) | Open | 5,383 | 8 | 9 |
| Caesars Sportsbook (New Jersey) | Close | 5,383 | 0 | 2 |
| Caesars Sportsbook (Tennessee) | Open | 5,611 | 9 | 10 |
| Caesars Sportsbook (Tennessee) | Close | 5,611 | 0 | 2 |
| DraftKings | Open | 11,859 | 73 | 4 |
| DraftKings | Close | 11,858 | 2 | 4 |
| ESPN BET | Open | 12,328 | 75 | 6 |
| ESPN BET | Close | 12,328 | 0 | 2 |
| MGM | Open | 5,316 | 1 | 3 |
| MGM | Close | 5,316 | 0 | 2 |
| PointsBet | Open | 1,586 | 6 | 1 |
| PointsBet | Close | 1,586 | 0 | 1 |
| SugarHouse | Open | 5,139 | 7 | 2 |
| SugarHouse | Close | 5,139 | 1 | 2 |
| Titanbets | Open | 5,409 | 8 | 2 |
| Titanbets | Close | 5,409 | 0 | 2 |
| Unibet | Open | 5,650 | 7 | 3 |
| Unibet | Close | 5,650 | 1 | 2 |

*Generated by `pilot/19_book_lines.R` on December 13, 2026; the results are in `19_book_lines.rds`.*

