# ==============================================================================
# Pre-game absences as a prediction adjustment (2026-12-15), no refit.
#   A team's known absences before a game: rotation players (>= 3 games played, >= 20 minutes a
#   game over their last 5 played) who did not play in the team's previous game, as a share of
#   the team's 200 minutes. Nothing after the previous game is used, unlike add_absences() (which
#   also asks whether the player plays later in the season). Split by how long the player has been
#   out: short (missed 1-2 games in a row so far) and long (3+), since the ratings absorb a long
#   absence through the games played without him.
#   Adjustment: pred_margin + b_short * net_short + b_long * net_long (net = home - away), with b fit
#   on the backtest residuals of earlier seasons only (walk-forward), scored on the next season.
#   Betting: the same adjustment against each book's opening and closing spread (19_book_lines.rds),
#   flat $1 bets, the gap rule fit walk-forward as in the 2026-12-15 tests.
#   Rscript pilot/20_pregame_absence.R   -> pilot/out/20_pregame_absence.rds, .md
# ==============================================================================

suppressMessages({ library(targets); library(dplyr) })
SEASONS <- 2015:2027
ROT_GAMES <- 3; ROT_MPG <- 20; WINDOW <- 5; SHORT_MAX <- 2
pay <- function(p) ifelse(p < 0, 100 / -p, p / 100)
implied <- function(p) 1 / (1 + pay(p))
odds <- function(q) ifelse(q >= 0.5, -100 * q / (1 - q), 100 * (1 - q) / q)
out <- list()

# ---- Pre-game absences, one row per team-game ----------------------------------
pregame_absences <- function(s) {
  pb <- tar_read_raw(paste0("data_", s))$player_box
  gm <- tar_read_raw(paste0("games_", s))
  g <- gm[gm$played %in% TRUE, c("game_id", "game_date", "home_id", "away_id")]
  tg <- bind_rows(transmute(g, game_id, game_date, team_id = home_id), transmute(g, game_id, game_date, team_id = away_id))
  pb$minutes <- coalesce(as.numeric(pb$minutes), 0)
  pb <- pb[!is.na(pb$athlete_id) & pb$game_id %in% g$game_id, ]
  x <- merge(tg, unique(pb[, c("team_id", "athlete_id")]), by = "team_id")
  k <- match(paste(x$game_id, x$athlete_id), paste(pb$game_id, pb$athlete_id))
  x$min <- coalesce(pb$minutes[k], 0)
  recent <- function(min) {                      # minutes a game over the last WINDOW games played before this one
    pl <- min > 0; cs <- c(0, cumsum(min[pl])); n <- cumsum(pl) - pl; lo <- pmax(n - WINDOW, 0)
    ifelse(n > 0, (cs[n + 1] - cs[lo + 1]) / pmax(n - lo, 1), 0)
  }
  streak <- function(a) { r <- integer(length(a)); run <- 0L; for (i in seq_along(a)) { run <- if (a[i]) run + 1L else 0L; r[i] <- run }; r }
  x <- x |> arrange(team_id, athlete_id, game_date, game_id) |> group_by(team_id, athlete_id) |>
    mutate(n_before = cumsum(min > 0) - (min > 0), mpg = recent(min),
           out = min == 0 & n_before >= ROT_GAMES & mpg >= ROT_MPG, run = streak(out)) |> ungroup()
  # what was known after each game, carried to the team's next one
  x |> group_by(team_id, game_id, game_date) |>
    summarise(short = sum(mpg[out & run <= SHORT_MAX]) / 200, long = sum(mpg[out & run > SHORT_MAX]) / 200, .groups = "drop") |>
    arrange(team_id, game_date, game_id) |> group_by(team_id) |>
    mutate(pre_short = lag(short, default = 0), pre_long = lag(long, default = 0)) |> ungroup() |>
    transmute(season = as.integer(s), game_id, team_id, pre_short, pre_long)
}
ab <- bind_rows(lapply(SEASONS, pregame_absences))

bt <- tar_read(backtest)$games |>
  filter(played, season %in% SEASONS, !is.na(pred_margin), !is.na(actual)) |>
  left_join(ab |> rename(home_id = team_id, h_short = pre_short, h_long = pre_long), by = c("season", "game_id", "home_id")) |>
  left_join(ab |> rename(away_id = team_id, a_short = pre_short, a_long = pre_long), by = c("season", "game_id", "away_id")) |>
  mutate(across(c(h_short, h_long, a_short, a_long), \(z) coalesce(z, 0)),
         net_short = h_short - a_short, net_long = h_long - a_long,
         sum_short = h_short + a_short, sum_long = h_long + a_long,
         res = actual - pred_margin, res_t = actual_total - pred_total,
         design = ifelse(season >= 2024, "daily", "weekly"))
out$share <- bt |> group_by(design) |> summarise(games = n(), any_short = mean(h_short > 0 | a_short > 0), any_long = mean(h_long > 0 | a_long > 0), .groups = "drop")

# ---- In-sample: residuals on the absences ------------------------------------
coefs <- function(m) { s <- summary(m)$coefficients; data.frame(term = rownames(s), est = s[, 1], se = s[, 2], row.names = NULL) }
out$fit_margin <- bind_rows(lapply(split(bt, bt$design), \(d) cbind(design = d$design[1], coefs(lm(res ~ net_short + net_long, d)))))
out$fit_total <- bind_rows(lapply(split(bt, bt$design), \(d) cbind(design = d$design[1], coefs(lm(res_t ~ sum_short + sum_long, d)))))

# ---- Walk-forward: b from earlier seasons, scored on the next ------------------
wf <- bind_rows(lapply(2017:2027, function(t) {
  tr <- bt[bt$season < t, ]; te <- bt[bt$season == t, ]
  m <- lm(res ~ 0 + net_short + net_long, tr); mt <- lm(res_t ~ 0 + sum_short + sum_long, tr)
  te |> mutate(b_short = coef(m)[["net_short"]], b_long = coef(m)[["net_long"]],
               adj = b_short * net_short + b_long * net_long, adj_t = predict(mt, te))
})) |> mutate(pred_adj = pred_margin + adj, tot_adj = pred_total + adj_t)
out$b_path <- wf |> distinct(season, b_short, b_long)
paired <- function(a, b) c(diff = mean(a - b), se = sd(a - b) / sqrt(length(a)))
score <- function(d) d |> summarise(
  games = n(), touched = mean(adj != 0),
  mae = mean(abs(actual - pred_margin)), mae_adj = mean(abs(actual - pred_adj)),
  d_mae = paired(abs(actual - pred_adj), abs(actual - pred_margin))[1], se_mae = paired(abs(actual - pred_adj), abs(actual - pred_margin))[2],
  d_rmse = sqrt(mean((actual - pred_adj)^2)) - sqrt(mean((actual - pred_margin)^2)),
  d_mae_total = mean(abs(actual_total - tot_adj) - abs(actual_total - pred_total), na.rm = TRUE),
  se_total = sd(abs(actual_total - tot_adj) - abs(actual_total - pred_total), na.rm = TRUE) / sqrt(sum(!is.na(actual_total))), .groups = "drop")
out$wf_design <- wf |> group_by(design) |> score()
out$wf_touched <- wf |> filter(adj != 0) |> group_by(design) |> score()
# against the closing line: does the adjustment move the model toward it?
out$wf_line <- wf |> filter(!is.na(line)) |> group_by(design) |> summarise(
  games = n(), gap = mean(abs(pred_margin - line)), gap_adj = mean(abs(pred_adj - line)),
  gap_touched = mean(abs(pred_margin - line)[adj != 0]), gap_adj_touched = mean(abs(pred_adj - line)[adj != 0]), .groups = "drop")

# ---- Betting, 2023-24 on: the adjusted edge against the books --------------------
bl <- readRDS("pilot/out/19_book_lines.rds")$one |> filter(market == "Spread")
bb <- bl |> inner_join(wf |> select(game_id, adj), by = "game_id") |>
  mutate(edge_adj = edge + adj, same = sign(edge_adj) == sign(edge),
         price_adj = ifelse(same, price, odds(1 + hold - implied(price))),   # the other side priced from the hold
         win_adj = sign(res) == sign(edge_adj),
         profit_adj = ifelse(push, 0, ifelse(win_adj, pay(price_adj), -1)))
slope <- function(y, e, cl) { m <- lm(y ~ e); c(slope = coef(m)[[2]], se = sqrt(sandwich::vcovCL(m, cluster = cl)[2, 2])) }
out$bet_all <- bb |> group_by(line) |> group_modify(~ {
  a <- slope(.x$res, .x$edge, .x$game_date); b <- slope(.x$res, .x$edge_adj, .x$game_date)
  tibble(bets = nrow(.x), flipped = mean(!.x$same), roi = mean(.x$profit), roi_adj = mean(.x$profit_adj),
         se = sd(.x$profit_adj) / sqrt(nrow(.x)), slope = a[["slope"]], slope_adj = b[["slope"]], slope_se = b[["se"]]) }) |> ungroup()
gap_rule <- function(d, edge, win, profit, price) {
  d$g <- abs(d[[edge]]); d$w <- d[[win]]; d$p <- d[[profit]]; d$pr <- d[[price]]
  bind_rows(lapply(2025:2027, function(t) {
    tr <- d[d$season < t & !d$push, ]; te <- d[d$season == t, ]
    m <- glm(w ~ g, binomial, tr); cut <- (qlogis(mean(implied(tr$pr))) - coef(m)[[1]]) / coef(m)[[2]]
    te[te$g >= cut, ] |> mutate(cut = cut)
  }))
}
rule <- function(d, lab, ...) { b <- gap_rule(d, ...); tibble(version = lab, bets = nrow(b), win = mean(b$w[!b$push]), roi = mean(b$p), se = sd(b$p) / sqrt(nrow(b)),
                                                            cuts = paste(sprintf("%.2f", pmax(unique(b$cut), 0)), collapse = ", ")) }
out$bet_rule <- bind_rows(lapply(c("Open", "Close"), function(ln) {
  d <- bb[bb$line == ln, ]
  bind_rows(rule(d, "Model", "edge", "win", "profit", "price"), rule(d, "Model + absences", "edge_adj", "win_adj", "profit_adj", "price_adj")) |> mutate(line = ln, .before = 1)
}))
saveRDS(out, "pilot/out/20_pregame_absence.rds")
for (n in names(out)) { cat("\n==", n, "\n"); print(as.data.frame(out[[n]]), digits = 3) }

# ---- Report ---------------------------------------------------------------
num <- function(x, d = 1) sub("^-", "−", formatC(x, format = "f", digits = d, big.mark = ","))
spct <- function(x) sub("^-", "−", sprintf("%+.1f%%", 100 * x))
ic <- function(n) formatC(n, format = "d", big.mark = ",")
fm <- out$fit_margin; ft <- out$fit_total
b <- \(des, term, d = fm) d$est[d$design == des & d$term == term]; s <- \(des, term, d = fm) d$se[d$design == des & d$term == term]
wd <- out$wf_design; wt <- out$wf_touched; wl <- out$wf_line; ba <- out$bet_all; br <- out$bet_rule
W <- \(d, des, col) d[[col]][d$design == des]
R <- \(ln, v, col) br[[col]][br$line == ln & br$version == v]
md <- c("# Do the players who missed the last game help the prediction?", "",
  sprintf(paste("The model knows nothing about who is playing, so I wanted to know how much it gives up by ignoring the absences anyone could see before tip-off.",
    "ESPN doesn't publish a college injury report, so I used the box scores; a rotation player (%d or more games, %d or more minutes a game over his last %d) who sat out his team's previous game counts as out for the next one.",
    "That uses nothing after the previous game. About %s of games since 2023-24 have a short absence on one side or the other (out one or two games in a row) and %s a long one (three or more)."),
    ROT_GAMES, ROT_MPG, WINDOW, sprintf("%.0f%%", 100 * out$share$any_short[out$share$design == "daily"]), sprintf("%.0f%%", 100 * out$share$any_long[out$share$design == "daily"])), "",
  sprintf("## Each 10%% of minutes out costs about %s points, whether the player just went out or has been out a while", num(-b("daily", "net_short") / 10, 2)), "",
  sprintf(paste("I regressed the model's miss on the difference in minutes out. Since 2023-24, 10%% of a team's minutes out is worth %s points (se %s) when the player just went out and %s (se %s) when he has been out three games or more;",
    "the weekly seasons before that give %s and %s. I expected the long absences to matter less, since the ratings learn from the games played without him; however, they cost about the same.",
    "Totals drop too, by %s points per 10%% of minutes out on a short absence."),
    num(b("daily", "net_short") / 10, 2), num(s("daily", "net_short") / 10, 2), num(b("daily", "net_long") / 10, 2), num(s("daily", "net_long") / 10, 2),
    num(b("weekly", "net_short") / 10, 2), num(b("weekly", "net_long") / 10, 2), num(-b("daily", "sum_short", ft) / 10, 2)), "",
  sprintf("## Out of sample, the adjustment trims the margin's error by %s points a game since 2023-24", num(-W(wd, "daily", "d_mae"), 3)), "",
  sprintf(paste("Each season gets coefficients fit only on the seasons before it. Since 2023-24 the mean absolute error falls from %s to %s points, a change of %s (se %s);",
    "on the %s games with an absence it falls by %s (se %s). The weekly seasons, 2016-17 to 2022-23, gain more, %s (se %s), since a week-old prediction misses more of who is out.",
    "Totals gain %s points (se %s). The weekly seasons and the totals are clear of zero, and the daily margins aren't; all of it is small compared to the %s points the closing line has over the model since 2023-24."),
    num(W(wd, "daily", "mae"), 2), num(W(wd, "daily", "mae_adj"), 2), num(W(wd, "daily", "d_mae"), 3), num(W(wd, "daily", "se_mae"), 3),
    ic(W(wt, "daily", "games")), num(-W(wt, "daily", "d_mae"), 3), num(W(wt, "daily", "se_mae"), 3),
    num(W(wd, "weekly", "d_mae"), 3), num(W(wd, "weekly", "se_mae"), 3), num(-W(wd, "daily", "d_mae_total"), 3), num(W(wd, "daily", "se_total"), 3),
    num(with(wf[wf$design == "daily" & !is.na(wf$line), ], mean(abs(actual - pred_margin)) - mean(abs(actual - line))), 2)), "",
  sprintf(paste("The adjustment doesn't move the model toward the closing line; the average gap between them is %s points before and %s after.",
    "So the market isn't pricing a missed game the way this proxy does, which makes sense if it knows who is actually coming back."),
    num(W(wl, "daily", "gap"), 2), num(W(wl, "daily", "gap_adj"), 2)), "",
  sprintf("## Against the books, the adjustment raises the slope but not the gap rule's return"), "",
  sprintf(paste("How much of the model's disagreement with the line shows up in the result? At the open, %s of it without the adjustment and %s with it (se %s); at the close, %s and %s.",
    "The adjustment flips the side on %s of games, and betting every game at the open returns %s compared to %s."),
    num(ba$slope[ba$line == "Open"], 2), num(ba$slope_adj[ba$line == "Open"], 2), num(ba$slope_se[ba$line == "Open"], 2),
    num(ba$slope[ba$line == "Close"], 2), num(ba$slope_adj[ba$line == "Close"], 2), sprintf("%.0f%%", 100 * ba$flipped[ba$line == "Open"]),
    spct(ba$roi_adj[ba$line == "Open"]), spct(ba$roi[ba$line == "Open"])), "",
  sprintf(paste("With the gap rule fit on earlier seasons, though, the adjusted model bets more games and does worse; at the open it returns %s on %s bets compared to %s on %s, and at the close %s compared to %s.",
    "The 2024-25 cutoff comes from a single season, and with the adjustment it drops to %s points, so it bets nearly every game that year."),
    spct(R("Open", "Model + absences", "roi")), ic(R("Open", "Model + absences", "bets")), spct(R("Open", "Model", "roi")), ic(R("Open", "Model", "bets")),
    spct(R("Close", "Model + absences", "roi")), spct(R("Close", "Model", "roi")), strsplit(R("Open", "Model + absences", "cuts"), ", ")[[1]][1]), "",
  "| Line | Version | Bets | Win % | Return | se | Cutoffs (points) |", "| :--- | :--- | ---: | ---: | ---: | ---: | :--- |",
  sprintf("| %s | %s | %s | %.1f%% | %s | %.1f | %s |", br$line, br$version, ic(br$bets), 100 * br$win, spct(br$roi), 100 * br$se, br$cuts), "",
  "*Flat $1 bets on the opening or closing spread, 2024-25 to 2026-27, one bet a game as in 19_book_lines. When the adjustment flips the side, that side's price comes from the book's hold. Cutoffs are for 2024-25, 2025-26 and 2026-27, each fit on the seasons before it; 0.00 means every game.*", "")
writeLines(md, "pilot/out/20_pregame_absence.md")
