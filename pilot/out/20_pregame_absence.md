# Do the players who missed the last game help the prediction?

The model knows nothing about who is playing, so I wanted to know how much it gives up by ignoring the absences anyone could see before tip-off. ESPN doesn't publish a college injury report, so I used the box scores; a rotation player (3 or more games, 20 or more minutes a game over his last 5) who sat out his team's previous game counts as out for the next one. That uses nothing after the previous game. About 25% of games since 2023-24 have a short absence on one side or the other (out one or two games in a row) and 29% a long one (three or more).

## Each 10% of minutes out costs about 0.55 points, whether the player just went out or has been out a while

I regressed the model's miss on the difference in minutes out. Since 2023-24, 10% of a team's minutes out is worth −0.55 points (se 0.11) when the player just went out and −0.49 (se 0.10) when he has been out three games or more; the weekly seasons before that give −0.59 and −0.60. I expected the long absences to matter less, since the ratings learn from the games played without him; however, they cost about the same. Totals drop too, by 0.35 points per 10% of minutes out on a short absence.

## Out of sample, the adjustment trims the margin's error by 0.006 points a game since 2023-24

Each season gets coefficients fit only on the seasons before it. Since 2023-24 the mean absolute error falls from 8.99 to 8.98 points, a change of −0.006 (se 0.005); on the 8,645 games with an absence it falls by 0.013 (se 0.010). The weekly seasons, 2016-17 to 2022-23, gain more, −0.017 (se 0.003), since a week-old prediction misses more of who is out. Totals gain 0.013 points (se 0.003). The weekly seasons and the totals are clear of zero, and the daily margins aren't; all of it is small compared to the 0.08 points the closing line has over the model since 2023-24.

The adjustment doesn't move the model toward the closing line; the average gap between them is 1.59 points before and 1.60 after. So the market isn't pricing a missed game the way this proxy does, which makes sense if it knows who is actually coming back.

## Against the books, the adjustment raises the slope but not the gap rule's return

How much of the model's disagreement with the line shows up in the result? At the open, 0.44 of it without the adjustment and 0.48 with it (se 0.05); at the close, 0.18 and 0.22. The adjustment flips the side on 9% of games, and betting every game at the open returns +1.2% compared to +0.6%.

With the gap rule fit on earlier seasons, though, the adjusted model bets more games and does worse; at the open it returns +1.0% on 10,045 bets compared to +1.6% on 7,264, and at the close −1.5% compared to −1.0%. The 2024-25 cutoff comes from a single season, and with the adjustment it drops to 0.00 points, so it bets nearly every game that year.

| Line | Version | Bets | Win % | Return | se | Cutoffs (points) |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| Open | Model | 7,264 | 53.6% | +1.6% | 1.1 | 0.83, 1.43, 1.30 |
| Open | Model + absences | 10,045 | 53.2% | +1.0% | 0.9 | 0.00, 1.11, 1.03 |
| Close | Model | 4,937 | 52.1% | −1.0% | 1.4 | 1.30, 2.02, 2.46 |
| Close | Model + absences | 7,825 | 51.8% | −1.5% | 1.1 | 0.00, 2.10, 2.23 |

*Flat $1 bets on the opening or closing spread, 2024-25 to 2026-27, one bet a game as in 19_book_lines. When the adjustment flips the side, that side's price comes from the book's hold. Cutoffs are for 2024-25, 2025-26 and 2026-27, each fit on the seasons before it; 0.00 means every game.*

