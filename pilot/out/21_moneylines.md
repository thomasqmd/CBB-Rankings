# Does the model do better against the moneyline?

Against the spread, the model beat the opening line and not the closing one, so I wanted to know whether the moneyline tells the same story. ESPN's odds feed has each book's opening and closing moneyline with its price, and the model gives a win probability for every game. That covers 18,474 games since 2023-24, at DraftKings when ESPN carries it and otherwise ESPN BET.

## The model's win probabilities are as good as the opening moneyline and worse than the closing one

The log loss is 0.5304 for the model compared to 0.5308 for the opening moneyline, with the hold taken out, and 0.5314 compared to 0.5284 for the closing one; the difference at the close is 3.4 standard errors. However, the model still adds something to both. Fit together, the outcome puts a weight of 0.49 (se 0.06) on the model next to the opening line and 0.31 (se 0.06) next to the closing one, which is the same thing the spread showed.

## Betting every side the model likes loses 1.7% at the open, and the long shots are why

If I bet $1 whenever the model's probability makes a side a good bet at the posted price, it returns −1.7% at the open (se 1.2) and −3.7% at the close. Nearly all of that comes from underdogs at +301 or longer, which return −18.2% at the open and −15.6% at the close. Leave them out and every other price band at the open comes out ahead, from +1.0% to +2.7%; however, I picked that cut after seeing the table, so it isn't a test.

| Line | Price | Bets | W–L | Win % | Break-even | Typical price | Return | se |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Open | −300 or shorter | 1,712 | 1,472–240 | 86.0% | 85.2% | −500 | +1.0% | 1.0 |
| Open | −299 to −101 | 4,269 | 2,688–1,581 | 63.0% | 61.9% | −155 | +1.6% | 1.2 |
| Open | +100 to +300 | 3,769 | 1,491–2,278 | 39.6% | 38.4% | +160 | +2.7% | 2.1 |
| Open | +301 or longer | 2,155 | 269–1,886 | 12.5% | 14.1% | +600 | −18.2% | 5.2 |
| Close | −300 or shorter | 1,395 | 1,192–203 | 85.4% | 85.6% | −500 | −0.2% | 1.1 |
| Close | −299 to −101 | 3,590 | 2,196–1,394 | 61.2% | 61.9% | −160 | −1.2% | 1.3 |
| Close | +100 to +300 | 4,324 | 1,658–2,666 | 38.3% | 38.0% | +160 | +0.6% | 2.0 |
| Close | +301 or longer | 2,680 | 346–2,334 | 12.9% | 14.4% | +600 | −15.6% | 4.7 |

*Flat $1 bets, one a game, when the model's probability times the payout beats the stake. The typical price is the median. The model makes the most of long shots because its probabilities, like the market's, are too high for them; on the closing line, home teams the market gives under 10% won 3.7% of the time, compared to 7.4% for the market and 7.3% for the model.*

## A blend of the model and the market, fit on earlier seasons, returns +1.7% at the open and −2.8% at the close

The honest version of leaving out the long shots is to let earlier seasons decide how much to trust the model next to the market, and then bet only when that blend says a side is a good bet. The blend weights the model at 0.52, 0.54, 0.54 against the opening line and 0.41, 0.40, 0.35 against the closing one, for 2024-25, 2025-26 and 2026-27 in turn. It returns +1.7% on 5,320 bets at the open (se 1.4) and −2.8% on 3,602 at the close (se 1.7), which matches the spread, where the open also showed a gain I can't tell apart from zero and the close showed a loss.

*64 book quotes whose moneyline favorite was the other team from that book's spread favorite, by two points or more, were left out.*

