# ==============================================================================
# The model against each book's opening and closing moneylines (2026-12-15). Flat $1 on a side
# when the model's win probability makes it a positive bet at that book's own price.
#   Predictions: the pipeline's backtest p_home (each game from the latest snapshot before it)
#   Lines: ESPN's per-book odds, already cached by 19_book_lines.R (moneyLine under open / close)
#   Book rows: only those 19_book_lines.R kept for the spread (mirrored neutral-court lines out),
#   one bet a game at DraftKings, else ESPN BET, else the first other book, as there
#   Rscript pilot/21_moneylines.R      -> pilot/out/21_moneylines.rds, .md
# ==============================================================================

suppressMessages({ library(targets); library(dplyr) })
source("R/01_ingest.R")
pay <- function(p) ifelse(p < 0, 100 / -p, p / 100)
implied <- function(p) 1 / (1 + pay(p))
ok_price <- function(p) !is.na(p) & abs(p) >= 100 & abs(p) <= 50000
PREFER <- c("DraftKings", "ESPN BET")
out <- list()

bl19 <- readRDS("pilot/out/19_book_lines.rds")
keep <- bl19$bets |> filter(market == "Spread") |> distinct(game_id, book, line, number)   # rows 19 kept
g <- tar_read(backtest)$games |> filter(played, season >= 2024, !is.na(p_home)) |>
  select(season, game_id, game_date, period, home, away, p_home, pred_margin, home_win)

# Moneylines, open and close, for every cached game
amer <- function(v) { v <- toupper(as.character(v %||% NA_character_)); if (v %in% c("EVEN", "EV")) return(100); suppressWarnings(as.numeric(v)) }
f <- raw_path("espn", "odds", sprintf("%d.json", g$game_id))
ml <- bind_rows(lapply(which(file.exists(f)), function(i) {
  it <- tryCatch(jsonlite::fromJSON(f[i], simplifyVector = FALSE)$items, error = \(e) NULL)
  if (!length(it)) return(NULL)
  one <- function(at) {
    side <- \(o) if (at == "open") o$open else o$close %||% o$current
    data.frame(game_id = g$game_id[i], book = vapply(it, \(p) p$provider$name %||% NA_character_, ""), line = at,
               home_ml = vapply(it, \(p) amer(side(p$homeTeamOdds)$moneyLine$american), 0),
               away_ml = vapply(it, \(p) amer(side(p$awayTeamOdds)$moneyLine$american), 0))
  }
  rbind(one("open"), one("close"))
})) |>
  mutate(book = dplyr::recode(book, "Draft Kings" = "DraftKings", "BetfairSportsbook" = "Betfair Sportsbook"),
         line = factor(line, c("open", "close"), c("Open", "Close"))) |>
  filter(ok_price(home_ml), ok_price(away_ml), !grepl("live odds", book, ignore.case = TRUE)) |>
  distinct(game_id, book, line, .keep_all = TRUE) |>
  inner_join(keep, by = c("game_id", "book", "line"))
# a moneyline favourite opposite that book's spread favourite (2+ points) is a mismatched quote
bad <- with(ml, abs(number) >= 2 & sign(implied(home_ml) - implied(away_ml)) == sign(number))
out$mismatched <- sum(bad)
ml <- ml[!bad, ]

d <- ml |> inner_join(g, by = "game_id") |>
  mutate(hold = implied(home_ml) + implied(away_ml) - 1,
         p_mkt = implied(home_ml) / (implied(home_ml) + implied(away_ml)),        # the hold removed proportionally
         ev_home = p_home * pay(home_ml) - (1 - p_home), ev_away = (1 - p_home) * pay(away_ml) - p_home,
         pick = ifelse(ev_home >= ev_away, "Home", "Away"), ev = pmax(ev_home, ev_away),
         price = ifelse(pick == "Home", home_ml, away_ml), p_pick = ifelse(pick == "Home", p_home, 1 - p_home),
         p_mkt_pick = ifelse(pick == "Home", p_mkt, 1 - p_mkt),
         win = ifelse(pick == "Home", home_win == 1, home_win == 0), profit = ifelse(win, pay(price), -1),
         dog = price > 0)
one <- d |> mutate(rank = match(book, PREFER, nomatch = length(PREFER) + 1L)) |>
  arrange(rank, book) |> distinct(line, game_id, .keep_all = TRUE) |> select(-rank)
out$games <- n_distinct(one$game_id); out$one <- one

# 1. Accuracy: the model's win probability vs the market's, same games
acc <- function(p, y) c(brier = mean((p - y)^2), logloss = -mean(y * log(p) + (1 - y) * log(1 - p)))
out$accuracy <- one |> group_by(line) |> group_modify(~ {
  y <- .x$home_win; pm <- pmin(pmax(.x$p_home, 1e-4), 1 - 1e-4)
  ll_d <- -(y * log(pm) + (1 - y) * log(1 - pm)) + (y * log(.x$p_mkt) + (1 - y) * log(1 - .x$p_mkt))
  enc <- summary(glm(y ~ qlogis(.x$p_mkt) + qlogis(pm), binomial))$coefficients
  tibble(games = nrow(.x), brier_model = acc(pm, y)[["brier"]], brier_mkt = acc(.x$p_mkt, y)[["brier"]],
         ll_model = acc(pm, y)[["logloss"]], ll_mkt = acc(.x$p_mkt, y)[["logloss"]], ll_diff_se = sd(ll_d) / sqrt(nrow(.x)),
         w_mkt = enc[2, 1], w_model = enc[3, 1], w_model_se = enc[3, 2])
}) |> ungroup()

# 2. Betting: flat $1 whenever the model makes one side a positive bet
summ <- function(x) x |> summarise(bets = n(), w = sum(win), l = sum(!win), win_pct = mean(win), breakeven = mean(implied(price)),
                                   avg_price = median(price), roi = mean(profit), roi_se = sd(profit) / sqrt(n()), profit = sum(profit), .groups = "drop")
pos <- one |> filter(ev > 0)
out$overall <- pos |> group_by(line) |> summ()
out$by_season <- pos |> group_by(line, season) |> summ()
out$by_ev <- pos |> mutate(ev_band = cut(ev, c(0, 0.02, 0.05, 0.10, Inf), c("0-2%", "2-5%", "5-10%", "10%+"))) |> group_by(line, ev_band) |> summ()
out$by_price <- pos |> mutate(band = cut(price, c(-Inf, -300, -100, 0, 300, Inf), c("−300 or shorter", "−299 to −101", "drop", "+100 to +300", "+301 or longer"))) |>
  filter(band != "drop") |> mutate(band = droplevels(band)) |> group_by(line, band) |> summ()
# where the model and market disagree most: the model's probability against the market's, by the market's
out$calib <- one |> filter(line == "Close") |> mutate(bin = cut(p_mkt, c(0, .1, .2, .35, .5, .65, .8, .9, 1))) |>
  group_by(bin) |> summarise(games = n(), market = mean(p_mkt), model = mean(p_home), actual = mean(home_win), .groups = "drop")

# 3. A blend fit on earlier seasons only: P(home) = logit^-1(a + b logit(market) + c logit(model)); bet when the blend says +EV
out$blend <- bind_rows(lapply(c("Open", "Close"), function(ln) {
  x <- one |> filter(line == ln)
  bind_rows(lapply(2025:2027, function(t) {
    tr <- x |> filter(season < t); te <- x |> filter(season == t)
    m <- glm(home_win ~ qlogis(p_mkt) + qlogis(pmin(pmax(p_home, 1e-4), 1 - 1e-4)), binomial, tr)
    pb <- predict(m, te, type = "response")
    te |> mutate(pb = pb, evh = pb * pay(home_ml) - (1 - pb), eva = (1 - pb) * pay(away_ml) - pb,
                 pick2 = ifelse(evh >= eva, "Home", "Away"), ev2 = pmax(evh, eva),
                 price2 = ifelse(pick2 == "Home", home_ml, away_ml), win2 = ifelse(pick2 == "Home", home_win == 1, home_win == 0),
                 profit2 = ifelse(win2, pay(price2), -1), w_model = coef(m)[[3]]) |> filter(ev2 > 0)
  }))
})) |> group_by(line) |> summarise(bets = n(), win_pct = mean(win2), roi = mean(profit2), roi_se = sd(profit2) / sqrt(n()),
                                   w_model = paste(sprintf("%.2f", unique(w_model)), collapse = ", "), .groups = "drop")
saveRDS(out, "pilot/out/21_moneylines.rds")
for (n in setdiff(names(out), "one")) { cat("\n==", n, "\n"); print(as.data.frame(out[[n]]), digits = 3) }

# ---- Report ---------------------------------------------------------------
spct <- function(x) sub("^-", "−", sprintf("%+.1f%%", 100 * x))
ic <- function(n) formatC(n, format = "d", big.mark = ",")
pr <- function(p) ifelse(p > 0, sprintf("+%d", round(p)), sub("^-", "−", sprintf("%d", round(p))))
a <- out$accuracy; o <- out$overall; bp <- out$by_price; bl <- out$blend; cb <- out$calib
A <- \(ln, col) a[[col]][a$line == ln]; O <- \(ln, col) o[[col]][o$line == ln]; B <- \(ln, col) bl[[col]][bl$line == ln]
P <- \(ln, band, col) bp[[col]][bp$line == ln & bp$band == band]
tab <- function(x, key, lab) c(sprintf("| Line | %s | Bets | W–L | Win %% | Break-even | Typical price | Return | se |", lab),
  "| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
  sprintf("| %s | %s | %s | %s–%s | %.1f%% | %.1f%% | %s | %s | %.1f |", x$line, x[[key]], ic(x$bets), ic(x$w), ic(x$l), 100 * x$win_pct, 100 * x$breakeven, pr(x$avg_price), spct(x$roi), 100 * x$roi_se))
md <- c("# Does the model do better against the moneyline?", "",
  sprintf(paste("Against the spread, the model beat the opening line and not the closing one, so I wanted to know whether the moneyline tells the same story.",
    "ESPN's odds feed has each book's opening and closing moneyline with its price, and the model gives a win probability for every game. That covers %s games since 2023-24, at DraftKings when ESPN carries it and otherwise ESPN BET."),
    ic(out$games)), "",
  sprintf("## The model's win probabilities are as good as the opening moneyline and worse than the closing one"), "",
  sprintf(paste("The log loss is %.4f for the model compared to %.4f for the opening moneyline, with the hold taken out, and %.4f compared to %.4f for the closing one; the difference at the close is %.1f standard errors.",
    "However, the model still adds something to both. Fit together, the outcome puts a weight of %.2f (se %.2f) on the model next to the opening line and %.2f (se %.2f) next to the closing one, which is the same thing the spread showed."),
    A("Open", "ll_model"), A("Open", "ll_mkt"), A("Close", "ll_model"), A("Close", "ll_mkt"), (A("Close", "ll_model") - A("Close", "ll_mkt")) / A("Close", "ll_diff_se"),
    A("Open", "w_model"), A("Open", "w_model_se"), A("Close", "w_model"), A("Close", "w_model_se")), "",
  sprintf("## Betting every side the model likes loses %.1f%% at the open, and the long shots are why", -100 * O("Open", "roi")), "",
  sprintf(paste("If I bet $1 whenever the model's probability makes a side a good bet at the posted price, it returns %s at the open (se %.1f) and %s at the close.",
    "Nearly all of that comes from underdogs at +301 or longer, which return %s at the open and %s at the close. Leave them out and every other price band at the open comes out ahead, from %s to %s; however, I picked that cut after seeing the table, so it isn't a test."),
    spct(O("Open", "roi")), 100 * O("Open", "roi_se"), spct(O("Close", "roi")), spct(P("Open", "+301 or longer", "roi")), spct(P("Close", "+301 or longer", "roi")),
    spct(min(bp$roi[bp$line == "Open" & bp$band != "+301 or longer"])), spct(max(bp$roi[bp$line == "Open" & bp$band != "+301 or longer"]))), "",
  tab(bp, "band", "Price"), "",
  sprintf(paste("*Flat $1 bets, one a game, when the model's probability times the payout beats the stake. The typical price is the median. The model makes the most of long shots because its probabilities, like the market's, are too high for them;",
    "on the closing line, home teams the market gives under 10%% won %.1f%% of the time, compared to %.1f%% for the market and %.1f%% for the model.*"),
    100 * cb$actual[1], 100 * cb$market[1], 100 * cb$model[1]), "",
  sprintf("## A blend of the model and the market, fit on earlier seasons, returns %s at the open and %s at the close", spct(B("Open", "roi")), spct(B("Close", "roi"))), "",
  sprintf(paste("The honest version of leaving out the long shots is to let earlier seasons decide how much to trust the model next to the market, and then bet only when that blend says a side is a good bet.",
    "The blend weights the model at %s against the opening line and %s against the closing one, for 2024-25, 2025-26 and 2026-27 in turn. It returns %s on %s bets at the open (se %.1f) and %s on %s at the close (se %.1f),",
    "which matches the spread, where the open also showed a gain I can't tell apart from zero and the close showed a loss."),
    B("Open", "w_model"), B("Close", "w_model"), spct(B("Open", "roi")), ic(B("Open", "bets")), 100 * B("Open", "roi_se"),
    spct(B("Close", "roi")), ic(B("Close", "bets")), 100 * B("Close", "roi_se")), "",
  sprintf("*%d book quotes whose moneyline favorite was the other team from that book's spread favorite, by two points or more, were left out.*", out$mismatched), "")
writeLines(md, "pilot/out/21_moneylines.md")
