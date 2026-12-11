# ==============================================================================
# The model against each book's opening and closing lines (2026-12-10). $1 on the model's side of
# every book's spread and total, at that book's own price for that line (not a flat -110): a win
# at -115 pays $0.87, at +105 $1.05; a push returns the stake.
#   Predictions: the pipeline's backtest (each game from the latest snapshot before it: a fit that
#                morning on the games before that day, DAILY_FIRST = 2023-24 on)
#   Lines: ESPN's per-book odds (read_espn_book_lines()), which carry prices from 2023-24
#   Rscript pilot/19_book_lines.R      -> pilot/out/19_book_lines.rds, .md and .png (cumulative profit)
# ==============================================================================

suppressMessages({ library(targets); library(dplyr); library(ggplot2) })
source("R/01_ingest.R")

FIRST <- 2024L                                               # the first season with ESPN's prices
NOT_BOOKS <- c("accuscore")                                  # a projection service, not a book
pay <- function(p) ifelse(p < 0, 100 / -p, p / 100)          # profit on a $1 win
implied <- function(p) 1 / (1 + pay(p))                      # break-even win rate at that price
ok_price <- function(p) !is.na(p) & abs(p) >= 100 & abs(p) <= 1000

g <- tar_read(backtest)$games |>
  filter(played, season >= FIRST) |>
  select(season, game_id, game_date, snap_date, kind, period, pred_margin, pred_total, actual, actual_total, spread, total_line)

# Every game's odds, fetched once. A file saved on or before game day may hold a pre-game
# `current` line instead of the close, so it is fetched again.
f <- raw_path("espn", "odds", sprintf("%d.json", g$game_id))
early <- file.exists(f) & as.Date(file.mtime(f)) <= g$game_date
invisible(fetch_espn_odds(g$game_id, refresh = g$game_id[early]))

bl <- read_espn_book_lines(g$game_id) |>
  rename(book_spread = spread) |>                            # g's `spread` is the pipeline's closing line
  mutate(book = dplyr::recode(book, "Draft Kings" = "DraftKings", "BetfairSportsbook" = "Betfair Sportsbook"), line = factor(line, c("open", "close"), c("Open", "Close"))) |>
  filter(!book %in% NOT_BOOKS) |>
  distinct(game_id, book, line, .keep_all = TRUE) |>
  inner_join(g, by = "game_id")

# Lines quoted from the wrong side: ESPN's feed sometimes mirrors a book's line on a neutral court
# (R/02_prep.R). A favourite opposite the pipeline's closing one, within 2 points of its mirror
# image and at least 2 points from pick'em, is taken as mirrored and dropped. Totals far from the
# closing total are dropped too.
bl$mirrored <- with(bl, !is.na(spread) & sign(book_spread) == -sign(spread) & abs(book_spread) >= 2 & abs(spread) >= 2 &
                      abs(book_spread + spread) <= 2) %in% TRUE
bl$odd_total <- with(bl, !is.na(total) & (total < 100 | total > 200 | (!is.na(total_line) & abs(total - total_line) > 15))) %in% TRUE
out <- list(games = nrow(g), dropped = bl |> group_by(book, line) |>
              summarise(rows = n(), mirrored = sum(mirrored), odd_total = sum(odd_total), .groups = "drop"))

# Spread: home when the model's margin is above the line's (-spread), away when below.
# Total: over when the model's total is above the book's. `number` is the book's line (home spread
# or total), kept to measure how it moved from open to close.
sp <- bl[!bl$mirrored, ] |>
  filter(!is.na(book_spread), ok_price(home_price), ok_price(away_price)) |>
  transmute(season, game_id, game_date, kind, period, book, line, market = "Spread", number = book_spread,
            edge = pred_margin + book_spread, res = actual + book_spread,
            price = ifelse(edge > 0, home_price, away_price), hold = implied(home_price) + implied(away_price) - 1,
            pick = ifelse(edge > 0, "Home", "Away"),
            fav = ifelse(book_spread == 0, "Pick'em", ifelse((edge > 0) == (book_spread < 0), "Favorite", "Underdog")))
to <- bl[!bl$odd_total, ] |>
  filter(!is.na(total), ok_price(over_price), ok_price(under_price)) |>
  transmute(season, game_id, game_date, kind, period, book, line, market = "Total", number = total,
            edge = pred_total - total, res = actual_total - total,
            price = ifelse(edge > 0, over_price, under_price), hold = implied(over_price) + implied(under_price) - 1,
            pick = ifelse(edge > 0, "Over", "Under"), fav = NA_character_)
bets <- bind_rows(sp, to) |>
  filter(edge != 0) |>
  mutate(win = sign(res) == sign(edge), push = res == 0,
         profit = ifelse(push, 0, ifelse(win, pay(price), -1)),
         profit_110 = ifelse(push, 0, ifelse(win, 100 / 110, -1)),     # the same bets at a flat -110
         gap = cut(abs(edge), c(0, 2, 4, 6, Inf), labels = c("0-2", "2-4", "4-6", "6+"), include.lowest = TRUE))
out$bets <- bets

summ <- function(d) d |> summarise(
  bets = n(), w = sum(win & !push), l = sum(!win & !push), p = sum(push),
  win_pct = w / (w + l), breakeven = mean(implied(price)[!push]), hold = mean(hold),
  roi = mean(profit), roi_se = sd(profit) / sqrt(n()), roi_110 = mean(profit_110),
  profit = sum(profit), .groups = "drop")                     # sums last: summarise() reuses names

# One bet a game for the combined tables: DraftKings where ESPN has it, else ESPN BET, else the
# first of the other books, so no game counts twice (2023-24 has up to eleven books a game)
PREFER <- c("DraftKings", "ESPN BET")
one <- bets |> mutate(rank = match(book, PREFER, nomatch = length(PREFER) + 1L)) |>
  arrange(rank, book) |> distinct(market, line, game_id, .keep_all = TRUE) |> select(-rank)
out$one <- one
out$overall <- one |> group_by(market, line) |> summ()
out$book_used <- one |> count(season, market, line, book)
out$by_season <- one |> group_by(market, line, season) |> summ()
out$by_pick <- bind_rows(one |> group_by(market, line, split = pick) |> summ(),
                         one |> filter(market == "Spread", fav != "Pick'em") |> group_by(market, line, split = fav) |> summ())
out$by_gap <- one |> group_by(market, line, gap) |> summ()
out$by_period <- one |> group_by(market, line, period) |> summ()
out$by_book <- bets |> group_by(market, line, book) |> summ()
out$by_book_season <- bets |> group_by(market, line, book, season) |> summ()

# Accuracy: the model, the opening line and the closing line against the result, on the games
# with both lines at the book used for the one-bet tables (margins from the home side)
lines1 <- one |> select(market, line, game_id, book, number) |>
  tidyr::pivot_wider(names_from = line, values_from = number) |> filter(!is.na(Open), !is.na(Close))
acc <- lines1 |> inner_join(g, by = "game_id") |>
  mutate(model = ifelse(market == "Spread", pred_margin, pred_total), y = ifelse(market == "Spread", actual, actual_total),
         open = ifelse(market == "Spread", -Open, Open), close = ifelse(market == "Spread", -Close, Close))
out$accuracy <- acc |> group_by(market) |> summarise(
  games = n(), mae_model = mean(abs(y - model)), mae_open = mean(abs(y - open)), mae_close = mean(abs(y - close)),
  d_open = mean(abs(y - model) - abs(y - open)), d_open_se = sd(abs(y - model) - abs(y - open)) / sqrt(n()),
  closer_open = mean((abs(y - model) < abs(y - open))[abs(y - model) != abs(y - open)]), .groups = "drop")

# Line movement: how far the book's line moved from open to close toward the side the model took
# at the open (points; > 0 = the market moved the model's way, the classic closing line value)
mv <- one |> filter(line == "Open") |> select(market, game_id, book, number, edge, profit) |>
  inner_join(bets |> filter(line == "Close") |> select(market, game_id, book, close = number), by = c("market", "game_id", "book")) |>
  mutate(toward = sign(edge) * ifelse(market == "Spread", number - close, close - number),
         move = factor(sign(toward), c(1, 0, -1), c("Toward the model", "No move", "Away from the model")))
out$movement <- mv |> group_by(market) |> summarise(        # new names: summarise() would reuse `toward`
  bets = n(), mean_pts = mean(toward), mean_se = sd(toward) / sqrt(n()),
  p_toward = mean(toward > 0), p_none = mean(toward == 0), p_away = mean(toward < 0), .groups = "drop")
out$movement_roi <- mv |> group_by(market, move) |>
  summarise(bets = n(), roi = mean(profit), roi_se = sd(profit) / sqrt(n()), .groups = "drop")
saveRDS(out, "pilot/out/19_book_lines.rds")

# ---- Chart: cumulative profit, one bet a game, in game order --------------------------------
cum <- one |> arrange(game_date, game_id) |> group_by(market, line) |>
  mutate(n = row_number(), cum = cumsum(profit)) |> ungroup()
starts <- cum |> filter(market == "Spread", line == "Open") |> group_by(season) |> summarise(n = min(n), .groups = "drop")
ends <- cum |> group_by(market, line) |> slice_max(n, n = 1) |> ungroup()
COL <- c(Open = "#257de0", Close = "#f47230")                 # validated pair (dataviz validator, light)
LTY <- c(Open = "solid", Close = "22")                        # line type too, so color is not the only cue
dollars <- \(x, sign = FALSE) sprintf("%s$%s", ifelse(x < 0, "−", if (sign) "+" else ""), scales::comma(abs(x), accuracy = 1))
p <- ggplot(cum, aes(n, cum, colour = line, linetype = line)) +
  geom_hline(yintercept = 0, colour = "#999999", linewidth = 0.4) +
  geom_vline(data = starts[-1, ], aes(xintercept = n), colour = "#e6e6e6", linewidth = 0.4) +
  geom_line(linewidth = 0.6) +
  geom_text(data = ends, aes(label = sprintf("%s %s", line, dollars(cum, TRUE))),
            hjust = -0.08, size = 3, colour = "#191919", show.legend = FALSE) +
  facet_wrap(~market, ncol = 1, scales = "free_y", labeller = as_labeller(c(Spread = "Spread", Total = "Total (over/under)"))) +
  scale_colour_manual(values = COL, name = NULL) +
  scale_linetype_manual(values = LTY, name = NULL) +
  scale_x_continuous(breaks = starts$n, labels = season_label(starts$season), expand = expansion(mult = c(0.01, 0.17))) +
  scale_y_continuous(labels = \(x) dollars(x)) +
  labs(title = "Profit from $1 a game on the model's side, 2023-24 on", x = NULL, y = NULL) +
  theme_minimal(base_size = 10) +
  theme(panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(),
        panel.grid.major.y = element_line(colour = "#eeeeee"), legend.position = "top", legend.justification = "left",
        legend.key.width = unit(22, "pt"), strip.text = element_text(face = "bold", hjust = 0), plot.title.position = "plot",
        axis.text = element_text(colour = "#666666"), axis.text.x = element_text(hjust = 0), panel.spacing.y = unit(14, "pt"))
ggsave("pilot/out/19_book_lines.png", p, width = 7, height = 5, dpi = 160, bg = "white")

# ---- Report (Thomas's voice: ~/.claude/CLAUDE.md "My prose") --------------------------------
pct <- \(x, d = 1) ifelse(is.na(x), "", sub("^-", "−", sprintf(paste0("%.", d, "f%%"), 100 * x)))
spct <- \(x) ifelse(is.na(x), "", sub("^-", "−", sprintf("%+.1f%%", 100 * x)))
num <- \(x, d = 2) sub("^-", "−", sprintf(paste0("%.", d, "f"), x))
money <- \(x) sprintf("%s$%s", ifelse(x < 0, "−", ""), formatC(abs(x), format = "f", digits = 2, big.mark = ","))
ci <- \(r, se) sprintf("%s to %s", spct(r - 1.96 * se), spct(r + 1.96 * se))
big <- \(x) format(x, big.mark = ",", trim = TRUE)
day <- \(d) sprintf("%s %d, %s", format(d, "%B"), as.integer(format(d, "%d")), format(d, "%Y"))
words <- \(x) if (length(x) < 3) paste(x, collapse = " and ") else paste0(paste(x[-length(x)], collapse = ", "), ", and ", x[length(x)])
md_table <- function(hdr, rows, left = 1) c(paste("|", paste(hdr, collapse = " | "), "|"),
  paste0("|", strrep(" :--- |", left), strrep(" ---: |", length(hdr) - left)), rows)
tab <- function(d, by, first, hold = FALSE) {
  d <- d[order(d[[by]], d$line), ]
  hdr <- c(first, "Line", "Bets", "W–L–P", "Win %", "Break-even", if (hold) "Hold", "Profit", "Return", "95% interval", "Return at −110")
  rows <- sprintf("| %s | %s | %s | %s–%s–%s | %s | %s |%s %s | %s | %s | %s |", d[[by]], d$line, big(d$bets),
                  big(d$w), big(d$l), d$p, pct(d$win_pct), pct(d$breakeven),
                  if (hold) paste0(" ", pct(d$hold), " |") else "", money(d$profit), spct(d$roi), ci(d$roi, d$roi_se), spct(d$roi_110))
  md_table(hdr, rows, left = 2)
}
# ahead / even / behind by the 95% interval of the return
call_it <- \(r, se) ifelse(r - 1.96 * se > 0, "ahead", ifelse(r + 1.96 * se < 0, "behind", "even"))
ov <- out$overall |> mutate(call = call_it(roi, roi_se), what = paste("the", ifelse(line == "Open", "opening", "closing"), tolower(market)))
row <- \(mk, ln) ov[ov$market == mk & ov$line == ln, ]
a <- out$accuracy; m <- out$movement; mr <- out$movement_roi
sa <- a[a$market == "Spread", ]; ta <- a[a$market == "Total", ]
sm <- m[m$market == "Spread", ]; tm <- m[m$market == "Total", ]
lag <- as.integer(g$game_date - g$snap_date)
used <- out$book_used |> filter(market == "Spread", line == "Open") |> group_by(season) |> arrange(desc(n)) |>
  summarise(txt = words(sprintf("%s %s", book, big(n))), .groups = "drop")

# The answer, from whichever of the four bets are ahead, even, or behind
so <- row("Spread", "Open")
answer <- if (any(ov$call == "ahead")) {
  sprintf("The answer is yes, against %s.", words(ov$what[ov$call == "ahead"]))
} else if (any(ov$call == "even")) "The answer is no, sort of." else "The answer is no."
even_txt <- if (any(ov$call == "even")) {
  e <- ov[ov$call == "even", ]
  paste(sprintf("Against %s the model is within noise of breaking even; it won %s of its bets when the prices needed %s, a return of %s (95%% interval %s).",
                e$what[1], pct(e$win_pct[1]), pct(e$breakeven[1]), spct(e$roi[1]), ci(e$roi[1], e$roi_se[1])),
        if (nrow(e) > 1) sprintf("The same goes for %s, at %s.", words(e$what[-1]), words(sprintf("%s (%s)", spct(e$roi[-1]), ci(e$roi[-1], e$roi_se[-1])))) else "")
} else ""
behind <- ov[ov$call == "behind", ]
behind_txt <- if (nrow(behind)) sprintf("Against %s it loses money, from %s to %s of every dollar bet.",
                                        words(behind$what), pct(-max(behind$roi)), pct(-min(behind$roi))) else ""
gap_txt <- function(d) {
  d <- d[d$market == "Spread" & d$line == "Open", ]
  sprintf("For spreads at the open, the return by the size of the gap was %s, for gaps of %s points.",
          words(spct(d$roi)), words(as.character(d$gap)))
}
d_txt <- if (abs(sa$d_open) < 1.96 * sa$d_open_se) "a difference I can't tell apart from zero" else
  sprintf("a small difference, %s standard errors from zero", num(sa$d_open / sa$d_open_se, 1))
up <- mr[mr$move == "Toward the model", ]; dn <- mr[mr$move == "Away from the model", ]
pk <- out$by_pick; share <- \(mk, sp) { x <- pk[pk$market == mk & pk$line == "Open", ]; x$bets[x$split == sp] / sum(x$bets[x$split %in% c(if (mk == "Total") c("Over", "Under") else c("Favorite", "Underdog"))]) }
per <- out$by_period |> filter(market == "Spread", line == "Open")
bb <- out$by_book |> filter(market == "Spread", line == "Open") |> arrange(desc(hold))
sea <- out$by_season |> filter(market == "Spread", line == "Open") |> arrange(season)
cap_end <- ends |> arrange(market, line)
endv <- \(mk, ln) cap_end$cum[cap_end$market == mk & cap_end$line == ln]

md <- c("# Can the model beat the sportsbooks?", "",
        paste("The model predicts a margin and a total for every game, and the sportsbooks post a spread and an over/under for",
              "the same games, so the natural question is whether betting the model's side of the line would have made money.",
              sprintf("Since 2023-24, ESPN's odds feed has each book's opening and closing line along with the price, which lets me bet $1 a game at the actual price compared to assuming −110. That covers %s games, from %s to %s.",
                      big(nrow(g)), day(min(g$game_date)), day(max(g$game_date)))), "",
        paste(answer, even_txt, behind_txt,
              "The closing lines are harder to beat than the opening ones, which is what we would expect, since the books move toward the money and the news between the open and the tip."), "",
        "![](19_book_lines.png)", "",
        sprintf(paste("*Betting the model's side of the opening spread ends at %s after %s games, compared to %s against the closing",
                      "spread; the totals lose %s at the open and %s at the close. One bet a game, at DraftKings when ESPN carries it",
                      "and otherwise ESPN BET, paid at that book's price. Each panel has its own scale.*"),
                dollars(endv("Spread", "Open"), TRUE), big(so$bets), dollars(endv("Spread", "Close"), TRUE),
                dollars(-endv("Total", "Open")), dollars(-endv("Total", "Close"))), "",
        tab(ov, "market", "Market"), "",
        "## The model is about as accurate as the opening spread, and the closing spread beats both", "",
        paste(sprintf("How close does the model actually get? On the same %s games, it misses the final margin by %s points on average, compared to %s for the opening spread and %s for the closing spread.",
                      big(sa$games), num(sa$mae_model), num(sa$mae_open), num(sa$mae_close)),
              sprintf("The opening spread is %s points better, %s; the closing spread is better than both.", num(sa$d_open, 3), d_txt),
              sprintf("Totals are further off; the model misses by %s points compared to %s for the opening total and %s for the closing one, which is why the over/under bets lose more.",
                      num(ta$mae_model), num(ta$mae_open), num(ta$mae_close))), "",
        md_table(c("Market", "Games", "Model", "Opening line", "Closing line", "Model minus opening line", "Model closer than the open"),
                 sprintf("| %s | %s | %s | %s | %s | %s (se %s) | %s |", a$market, big(a$games), num(a$mae_model),
                         num(a$mae_open), num(a$mae_close), num(a$d_open, 3), num(a$d_open_se, 3), pct(a$closer_open))), "",
        "*Mean absolute error against the final margin or total, in points, on the games with both lines at the book used above.*", "",
        "## After the open, the lines tend to move toward the model", "",
        paste("I think this is the most interesting part.",
              sprintf("Between the open and the close, the spread moved toward the side the model took in %s of games and away from it in %s, an average of %s points in the model's favor; the total moved toward it in %s and away in %s.",
                      pct(sm$p_toward, 0), pct(sm$p_away, 0), num(sm$mean_pts), pct(tm$p_toward, 0), pct(tm$p_away, 0)),
              "So the market often comes around to the model by tip-off, which suggests it sees something the opening line doesn't;",
              "however, some of this is timing, which I can't fully separate, since a same-day fit can use the previous night's results and an opening line posted the day before may not reflect them."), "",
        md_table(c("Market", "Bets", "Toward the model", "No move", "Away from the model", "Average move (points)"),
                 sprintf("| %s | %s | %s | %s | %s | %s (se %s) |", m$market, big(m$bets), pct(m$p_toward), pct(m$p_none),
                         pct(m$p_away), num(m$mean_pts), num(m$mean_se))), "",
        paste(sprintf("The bets the market later moved toward returned %s on spreads and %s on totals, and the ones it moved away from %s and %s.",
                      spct(up$roi[up$market == "Spread"]), spct(up$roi[up$market == "Total"]),
                      spct(dn$roi[dn$market == "Spread"]), spct(dn$roi[dn$market == "Total"])),
              "That split uses the close, so it describes the bets after the fact and isn't something we could bet on."), "",
        with(mr, md_table(c("Market", "Which way the line moved", "Bets", "Return at the open", "95% interval"),
             sprintf("| %s | %s | %s | %s | %s |", market, move, big(bets), spct(roi), ci(roi, roi_se)), left = 2)), "",
        if (all(sea$roi - 1.96 * sea$roi_se < 0 & sea$roi + 1.96 * sea$roi_se > 0))
          "## No single season is clearly ahead or behind against the opening spread" else
          sprintf("## Against the opening spread, %s was the best season", season_label(sea$season[which.max(sea$roi)])), "",
        paste(sprintf("Season by season, the return against the opening spread was %s for %s.", words(spct(sea$roi)), words(season_label(sea$season))),
              "With five or six thousand games a season, each interval is still about five points wide, so no single season says much on its own."), "")
for (mk in c("Spread", "Total")) {
  pick <- \(d) d[d$market == mk, ]
  md <- c(md, sprintf("### %s", if (mk == "Spread") "Spreads" else "Totals"), "",
          tab(pick(out$by_season) |> mutate(season = season_label(season)), "season", "Season"), "")
}
PICKS <- c("Away", "Home", "Favorite", "Underdog", "Over", "Under")
gs <- out$by_gap |> filter(market == "Spread", line == "Open")
md <- c(md, sprintf("## The model leans to the underdog on %s of spreads and the over on %s of totals",
                    pct(share("Spread", "Underdog"), 0), pct(share("Total", "Over"), 0)), "",
        paste("Does the side it takes make a difference? Here are the results split by home and away and by favorite and underdog for spreads,",
              "and by over and under for totals."), "",
        tab(out$by_pick |> mutate(split = factor(paste(market, tolower(split), sep = ", "),
                                                 paste(rep(c("Spread", "Total"), c(4, 2)), tolower(PICKS), sep = ", "))), "split", "Pick"), "",
        if (gs$roi[gs$gap == "0-2"] == min(gs$roi)) "## Spread bets returned the least when the model was within two points of the line" else
          "## The size of the disagreement made no steady difference", "",
        paste("Does a bigger disagreement with the book pay more? The gap is how far the model's number was from the book's, in points.", gap_txt(out$by_gap)), "")
for (mk in c("Spread", "Total")) md <- c(md, sprintf("### %s", if (mk == "Spread") "Spreads" else "Totals"), "",
                                       tab(out$by_gap[out$by_gap$market == mk, ], "gap", "Gap (points)"), "")
md <- c(md, sprintf("## Against the opening spread, the model did %s in November and December than from January on",
                    if (per$roi[per$period == "Nov-Dec"] > per$roi[per$period == "Jan-Apr"]) "better" else "worse"), "",
        sprintf(paste("Early in the season the model leans more on its preseason prior, so I split the games there. Against the opening",
                      "spread it returned %s in November and December and %s from January on."),
                spct(per$roi[per$period == "Nov-Dec"]), spct(per$roi[per$period == "Jan-Apr"])), "")
for (mk in c("Spread", "Total")) md <- c(md, sprintf("### %s", if (mk == "Spread") "Spreads" else "Totals"), "",
                                       tab(out$by_period[out$by_period$market == mk, ] |>
                                             mutate(period = ifelse(period == "Nov-Dec", "November–December", "January–April")), "period", "Period"), "")
md <- c(md, "## Book by book, where the price makes a difference", "",
        paste("Most of this is 2023-24, the only season ESPN carried more than one or two books.",
              sprintf("The hold, the book's margin built into its two prices, ranges from %s to %s, and the books with the highest, %s, cost the most; their return at −110 is close to everyone else's.",
                      pct(min(bb$hold)), pct(max(bb$hold)), words(head(bb$book, 2)))), "")
for (mk in c("Spread", "Total")) {
  b <- out$by_book[out$by_book$market == mk, ]; b$book <- factor(b$book, names(sort(tapply(-b$bets, b$book, sum))))
  md <- c(md, sprintf("### %s", if (mk == "Spread") "Spreads" else "Totals"), "", tab(b, "book", "Book", hold = TRUE), "")
}
md <- c(md, "## Where the numbers come from", "",
        paste("Each bet is $1 on the model's side of the line, paid at the book's own price for that line, so a win at −115 pays $0.87 and a win at +105 pays $1.05; a push returns the stake.",
              "Break-even is the win rate those prices needed, and the return at −110 scores the same bets at a flat −110."), "",
        paste("The lines come from ESPN's odds feed, which has each book's opening and closing line with prices from 2023-24 on; the open is the book's first line and the close its last before the game.",
              "The feed only carries ESPN's partner books, which were about ten in 2023-24, ESPN BET in 2024-25, ESPN BET and then DraftKings in 2025-26, and DraftKings this season.",
              "The combined tables use one bet a game, at DraftKings when the feed has it and otherwise ESPN BET:",
              paste0(paste(sprintf("%s, %s", season_label(used$season), used$txt), collapse = "; "), ".")), "",
        sprintf(paste("Each game is predicted by the latest fit before it, which from 2023-24 on is a fit on the morning of the game,",
                      "using the games before that day. Right now %s of games have a same-day fit; the rest use the most recent one before them,",
                      "a median of %s earlier."),
                pct(mean(lag == 0), 0), { k <- stats::median(lag[lag > 0]); if (k == 1) "1 day" else paste(k, "days") }), "",
        paste("I dropped a spread whose favorite is the mirror image of the closing line, which happens when ESPN quotes a neutral-court game from the wrong side, and a total more than 15 points from the closing total.",
              "I also left out accuscore, which is a projection service and not a book."), "",
        with(out$dropped, md_table(c("Book", "Line", "Rows", "Mirrored spreads", "Odd totals"),
             sprintf("| %s | %s | %s | %d | %d |", book, line, big(rows), mirrored, odd_total), left = 2)), "",
        sprintf("*Generated by `pilot/19_book_lines.R` on %s; the results are in `19_book_lines.rds`.*", day(Sys.Date())), "")
writeLines(md, "pilot/out/19_book_lines.md")
print(out$overall |> select(market, line, bets, win_pct, breakeven, roi, roi_se))
