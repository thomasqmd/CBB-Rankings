# ==============================================================================
# Dashboard data: compact tables for docs/dashboard.qmd (Quarto + Observable JS).
#
#   ranks  one row per (season, snapshot, D1 team): resume, power, tempo, offence / defence,
#          field odds, team sheet, polls
#   snaps  one row per snapshot: date, label, games so far, gates, home court, game noise
#   games  one row per (game, D1 side): result, the model's pregame margin / win chance / total
#          (from the snapshot before the game), the closing line, and for games not yet played
#          the latest snapshot's numbers; wab_game = what the result earned against the benchmark
#   teams  ESPN id, name, abbreviation, logos (ESPN's CDN)
# Only the last DASH_SEASONS seasons go into the page (each season is ~8,000 ranking rows).
# ==============================================================================

DASH_SEASONS <- 4L

fetch_espn_teams <- function() {
  dest <- raw_path("espn", "teams.json")
  if (stale(dest, 24 * 30)) utils::download.file(sprintf("%s/teams?limit=500", ESPN_SITE), dest, quiet = TRUE)
  x <- jsonlite::fromJSON(dest, simplifyVector = FALSE)$sports[[1]]$leagues[[1]]$teams
  data.frame(id = vapply(x, \(t) as.integer(t$team$id), integer(1)),
             abbr = vapply(x, \(t) t$team$abbreviation %||% NA_character_, character(1)),
             short = vapply(x, \(t) t$team$shortDisplayName %||% NA_character_, character(1)))
}

# Columns a table may lack (snapshots built before a column existed) as NA
need <- function(df, cols) { for (k in cols) if (is.null(df[[k]])) df[[k]] <- rep(NA_real_, nrow(df)); df }

snap_label <- function(d, kind) {
  ifelse(kind == "preseason", "Preseason", ifelse(kind == "selection", "Selection Monday",
         ifelse(kind == "final", "Final", paste(format(d, "%b"), as.integer(format(d, "%d"))))))
}

# snapshots: combine_snapshots() output; games: list of games_<s>; teams: list of teams_<s>;
# backtest: run_backtest() output (its games carry each prediction with its result)
# torvik: torvik_snapshots() rows (Torvik's ratings the day before each snapshot), shown beside ours
#   with the resume recomputed from them (tv_wab, tv_rrk; torvik_resume()) and Torvik's own WAB;
# champs: conference champions (season, conf, game_date, team_id), for that resume's automatic bids
# Each played D1 game's opening and closing spread, with both sides' prices, from one book
# (DraftKings, else ESPN BET, else another) in ESPN's odds feed: the Games tab's Model vs. Vegas card.
# Odds are fetched once per game; a file saved on or before game day may hold a pre-game line in
# place of the close, so it is fetched again. An opening spread that is the mirror image of the
# close (ESPN quoting a neutral-court game from the wrong side) is dropped.
dash_book_spreads <- function(games) {
  g <- dplyr::bind_rows(lapply(games, \(x) x[x$division %in% "d1" & x$played %in% TRUE, c("game_id", "game_date")]))
  if (!nrow(g)) return(NULL)
  f <- raw_path("espn", "odds", sprintf("%d.json", g$game_id))
  early <- file.exists(f) & as.Date(file.mtime(f)) <= g$game_date
  invisible(fetch_espn_odds(g$game_id, refresh = g$game_id[early]))
  bl <- read_espn_book_lines(g$game_id)
  bl$book[bl$book == "Draft Kings"] <- "DraftKings"
  ok <- \(p) !is.na(p) & abs(p) >= 100
  bl <- bl[!is.na(bl$spread) & ok(bl$home_price) & ok(bl$away_price), c("game_id", "book", "line", "spread", "home_price", "away_price")]
  w <- tidyr::pivot_wider(bl, names_from = "line", values_from = c("spread", "home_price", "away_price"))
  w <- w[!is.na(w$spread_open) & !is.na(w$spread_close), ]
  w <- w[order(match(w$book, c("DraftKings", "ESPN BET"), nomatch = 3L), w$book), ]
  w <- w[!duplicated(w$game_id), ]
  mirrored <- sign(w$spread_open) != sign(w$spread_close) & abs(w$spread_open) >= 2 & abs(w$spread_close) >= 2 &
    abs(w$spread_open + w$spread_close) <= 2
  as.data.frame(w[!mirrored, ])
}

# NCAA tournament region and round from CBBD's game notes ("Men's Basketball Championship - East Region - Sweet 16"):
# round 0 First Four, 1 first round ... 4 Elite Eight, 5 Final Four, 6 title game; region NA from the Final Four on
ncaa_round_region <- function(season) {
  g <- Filter(\(x) identical(x$tournament, "NCAA"), read_cbbd(season, "games"))
  if (!length(g)) return(data.frame(game_id = integer(), region = character(), round = integer()))
  n <- vapply(g, \(x) as.character(x$gameNotes %||% NA_character_), character(1))
  rounds <- c("First Four" = 0L, "1st Round" = 1L, "2nd Round" = 2L, "Sweet 16" = 3L, "Elite 8" = 4L, "Final Four" = 5L, "National Championship" = 6L)
  data.frame(game_id = vapply(g, \(x) as.integer(x$sourceId %||% NA_integer_), integer(1)),
             region = ifelse(grepl(" Region - ", n), sub(".* - (.+) Region - .*", "\\1", n), NA_character_),
             round = unname(rounds[sub(".* - ", "", n)]))
}

build_dashboard_data <- function(snapshots, games, teams, backtest, cfg = model_config(), seasons = NULL,
                                 torvik = NULL, champs = NULL, book = NULL) {
  all_s <- sort(unique(snapshots$ratings$season))
  seasons <- if (is.null(seasons)) utils::tail(all_s, DASH_SEASONS) else intersect(seasons, all_s)
  # daily snapshots (DAILY_FIRST on) feed the backtest's predictions; the dashboard keeps the weekly series
  keep <- function(df) df[df$season %in% seasons & !(if (is.null(df$kind)) FALSE else df$kind %in% "daily"), ]
  rt <- need(keep(snapshots$ratings), c("tempo", "off", "def", "tempo_eff", "total_eff"))
  rs <- need(keep(snapshots$resume), c("proj_wab", "p_auto", "p_at_large", "p_field", "p_conf_reg", "luck", "sor", "colley",
                                       paste0("q", rep(1:4, each = 2), c("_w", "_l"))))
  pa <- need(keep(snapshots$params), c("mu_p", "mu_t"))
  pa$mu_p <- dplyr::coalesce(pa$mu_p, TEMPO$mu_p); pa$mu_t <- dplyr::coalesce(pa$mu_t, TEMPO$mu_t)
  rt$tempo_eff <- dplyr::coalesce(rt$tempo_eff, 0); rt$total_eff <- dplyr::coalesce(rt$total_eff, 0)
  gt <- keep(snapshots$gates)
  pl <- if (is.null(snapshots$polls)) NULL else keep(snapshots$polls)

  sn <- unique(rt[, c("season", "snap_date", "kind")])
  sn <- sn[order(sn$season, sn$snap_date), ]
  sn$w <- stats::ave(seq_len(nrow(sn)), sn$season, FUN = seq_along) - 1L
  key <- function(df) paste(df$season, df$snap_date)
  wof <- function(df) sn$w[match(key(df), key(sn))]

  r <- dplyr::left_join(rt, rs[, setdiff(names(rs), c("team", "conf", "kind"))], by = c("season", "snap_date", "team_id"))
  r <- r |>
    dplyr::group_by(season, snap_date) |>
    dplyr::mutate(prk = rank(-rating, ties.method = "first"),
                  rrk = if (all(is.na(wab))) NA_integer_ else rank(-wab, ties.method = "first", na.last = "keep"),
                  off_rk = rank(-off, ties.method = "first", na.last = "keep"), def_rk = rank(def, ties.method = "first", na.last = "keep"),
                  tempo_rk = rank(-tempo, ties.method = "first", na.last = "keep"),
                  sos_rk = if (all(is.na(sos))) NA_integer_ else rank(-sos, ties.method = "first", na.last = "keep"),
                  sor_rk = if (all(is.na(sor))) NA_integer_ else rank(sor, ties.method = "first", na.last = "keep"),
                  colley_rk = if (all(is.na(colley))) NA_integer_ else rank(-colley, ties.method = "first", na.last = "keep")) |>
    dplyr::ungroup()
  # polls: the latest AP / Coaches release on or before each snapshot (match_polls())
  if (!is.null(pl) && nrow(pl)) {
    pk <- function(p) { x <- pl[pl$poll == p & !is.na(pl$rank), ]; x$rank[match(paste(key(r), r$team_id), paste(key(x), x$team_id))] }
    r$ap <- pk("AP"); r$coaches <- pk("Coaches")
  } else r$ap <- r$coaches <- NA_integer_
  # the committee's seeds, shown from Selection Monday on
  seed <- dplyr::bind_rows(lapply(games[as.character(seasons)], function(g) {
    x <- g[g$ncaa %in% TRUE, ]
    unique(rbind(data.frame(season = x$season, team_id = x$home_id, seed = x$home_seed), data.frame(season = x$season, team_id = x$away_id, seed = x$away_seed)))
  }))
  r$seed <- if (nrow(seed)) seed$seed[match(paste(r$season, r$team_id), paste(seed$season, seed$team_id))] else NA_integer_
  sel <- stats::ave(as.numeric(r$snap_date) * (r$kind %in% "selection"), r$season, FUN = max)
  r$seed[as.numeric(r$snap_date) < sel | sel == 0] <- NA_integer_
  el <- dplyr::bind_rows(lapply(teams[as.character(seasons)], \(t) data.frame(team_id = t$team_id, elig = team_eligible(t))), .id = "season")
  r$elig <- el$elig[match(paste(r$season, r$team_id), paste(el$season, el$team_id))] %in% TRUE

  # Torvik at each snapshot: his rating, T-Rank and own WAB, and our resume formula on his ratings
  r$tv <- r$tv_rk <- r$tv_pwab <- r$tv_pwab_rk <- r$tv_wab <- r$tv_rrk <- NA
  tv <- if (is.null(torvik)) NULL else torvik[torvik$season %in% seasons, ]
  if (!is.null(tv) && nrow(tv)) {
    tv$tv <- tv$adj_o - tv$adj_d
    tv <- need(tv, c("rank", "wab"))
    m <- match(paste(key(r), r$team_id), paste(key(tv), tv$team_id))
    r$tv <- tv$tv[m]; r$tv_rk <- tv$rank[m]; r$tv_pwab <- tv$wab[m]
    # ranks among the D1 teams we list (Torvik's file can hold a team in transition we don't)
    r <- r |>
      dplyr::group_by(season, snap_date) |>
      dplyr::mutate(tv_rk = rank(tv_rk, ties.method = "first", na.last = "keep"),
                    tv_pwab_rk = rank(-tv_pwab, ties.method = "first", na.last = "keep")) |>
      dplyr::ungroup()
    for (k in unique(key(r)[!is.na(r$rrk)])) {
      i <- which(key(r) == k); s <- r$season[i[1]]; d <- r$snap_date[i[1]]
      p <- pa[key(pa) == k, ]
      g <- games[[as.character(s)]]
      g <- g[g$division %in% "d1" & g$played %in% TRUE & g$game_date < d, ]
      ch <- if (is.null(champs)) integer() else champs$team_id[champs$season == s & champs$game_date < d]
      res <- torvik_resume(data.frame(team_id = r$team_id[i], conf = r$conf[i], eligible = r$elig[i]), g,
                           data.frame(team_id = r$team_id[i], tv = r$tv[i]), r$rating[i],
                           list(hca = p$hca, sigma_game = p$sigma_game, nu = p$nu), field_size(s, cfg), ch)
      j <- match(r$team_id[i], res$team_id)
      r$tv_wab[i] <- res$tv_wab[j]; r$tv_rrk[i] <- res$tv_rrk[j]
    }
  }

  num <- function(x, d) round(x, d)
  ranks <- data.frame(
    s = r$season, w = wof(r), id = r$team_id, team = r$team, conf = r$conf, elig = r$elig,
    wins = r$wins, losses = r$losses, wab = num(r$wab, 2), wab_lo = num(r$wab_lo, 2), wab_hi = num(r$wab_hi, 2),
    rrk = r$rrk, rrk_lo = round(r$wab_rank_lo), rrk_hi = round(r$wab_rank_hi),
    pw = num(r$rating, 1), pw_lo = num(r$lo, 1), pw_hi = num(r$hi, 1), pw_sd = num(r$sd, 2),
    prk = r$prk, prk_lo = round(r$rank_lo), prk_hi = round(r$rank_hi),
    off = num(r$off, 1), def = num(r$def, 1), off_rk = r$off_rk, def_rk = r$def_rk, tempo = num(r$tempo, 1), tempo_rk = r$tempo_rk,
    sos = num(r$sos, 3), sos_rk = r$sos_rk, proj_wab = num(r$proj_wab, 2),
    p_field = num(r$p_field, 3), p_auto = num(r$p_auto, 3), p_al = num(r$p_at_large, 3), p_reg = num(r$p_conf_reg, 3),
    q1w = r$q1_w, q1l = r$q1_l, q2w = r$q2_w, q2l = r$q2_l, q3w = r$q3_w, q3l = r$q3_l, q4w = r$q4_w, q4l = r$q4_l,
    luck = num(r$luck, 2), sor_rk = r$sor_rk, colley_rk = r$colley_rk, ap = r$ap, coaches = r$coaches, seed = r$seed,
    tv = num(r$tv, 1), tv_rk = r$tv_rk, tv_wab = num(r$tv_wab, 2), tv_rrk = r$tv_rrk,
    tv_pwab = num(r$tv_pwab, 2), tv_pwab_rk = r$tv_pwab_rk)

  pa$w <- wof(pa); gt$w <- wof(gt)
  snaps <- data.frame(s = sn$season, w = sn$w, date = format(sn$snap_date), kind = sn$kind, label = snap_label(sn$snap_date, sn$kind))
  m <- match(key(sn), key(pa)); mg <- match(key(sn), key(gt))
  snaps$n_games <- pa$n_games[m]
  snaps$hca <- round(pa$hca[m] * pa$mu_p[m] / 100, 2)            # points at league-average tempo
  snaps$hca100 <- round(pa$hca[m], 2)
  snaps$mu_p <- round(pa$mu_p[m], 1)
  snaps$sigma_game <- round(pa$sigma_game[m], 2); snaps$nu <- round(pa$nu[m], 1)
  snaps$bench_rank <- round(pa$bench_rank[m], 1)
  snaps$passed <- gt$pass[mg]
  snaps$field <- vapply(snaps$s, field_size, integer(1), cfg = cfg)

  # games: pregame predictions from the backtest (the latest snapshot before each game),
  # unplayed games from the latest snapshot of the season
  bt <- need(backtest$games[backtest$games$season %in% seasons, ], "pred_total")
  sides <- dplyr::bind_rows(lapply(games[as.character(seasons)], function(g) {
    g <- need(g[g$division %in% "d1", ], "cbbd_status")
    # conference regular-season games: a November event's game between two members, or a conference
    # tournament game, is not one (conf_regular())
    g$conf_game <- !is.na(g$home_conf) & g$home_conf == g$away_conf & !(g$game_type %in% "TRNMNT")
    b <- bt[match(paste(g$season, g$game_id), paste(bt$season, bt$game_id)), ]
    bk <- if (is.null(book)) data.frame(spread_open = rep(NA_real_, nrow(g))) else book[match(g$game_id, book$game_id), ]
    for (k in c("spread_close", "home_price_open", "away_price_open", "home_price_close", "away_price_close")) if (is.null(bk[[k]])) bk[[k]] <- NA_real_
    latest <- max(rt$snap_date[rt$season == g$season[1]])
    lr <- rt[rt$season == g$season[1] & rt$snap_date == latest, ]
    lp <- pa[pa$season == g$season[1] & pa$snap_date == latest, ]
    rate <- function(id) lr$rating[match(id, lr$team_id)]
    temp <- function(id) lr$tempo_eff[match(id, lr$team_id)]
    tot <- function(id) lr$total_eff[match(id, lr$team_id)]
    poss <- lp$mu_p + temp(g$home_id) + temp(g$away_id)
    fut_m <- (rate(g$home_id) - rate(g$away_id) + lp$hca * game_site(g)) * poss / 100
    fut_wp <- stats::pt((rate(g$home_id) - rate(g$away_id) + lp$hca * game_site(g)) / (lp$sigma_game / sqrt(poss / 70)), df = lp$nu)
    fut_t <- poss * (lp$mu_t + tot(g$home_id) + tot(g$away_id)) / 100
    # what each result earned against the latest benchmark (posterior means)
    bench <- sort(lr$rating, decreasing = TRUE)[max(1, round(lp$bench_rank))]
    pb <- function(opp, v) stats::pt((bench - rate(opp) + lp$hca * v) / (lp$sigma_game / sqrt(dplyr::coalesce(g$poss_reg, 70) / 70)), df = lp$nu)
    played <- g$played %in% TRUE
    nrr <- ncaa_round_region(g$season[1]); nr <- nrr[match(g$game_id, nrr$game_id), ]
    # unplayed games CBBD lists as postponed or cancelled: no projection
    off <- ifelse(!played & g$cbbd_status %in% c("postponed", "cancelled", "canceled"), sub("canceled", "cancelled", g$cbbd_status), NA)
    fut_m[!is.na(off)] <- NA; fut_wp[!is.na(off)] <- NA; fut_t[!is.na(off)] <- NA
    one <- function(home) {
      sg <- if (home) 1 else -1
      data.frame(s = g$season, game_id = g$game_id, date = format(g$game_date),
                 id = if (home) g$home_id else g$away_id, team = if (home) g$home else g$away,
                 opp_id = if (home) g$away_id else g$home_id, opp = if (home) g$away else g$home,
                 venue = ifelse(game_site(g) == 0, "N", ifelse(game_site(g) * sg > 0, "H", "A")),
                 conf_game = g$conf_game, tourn = g$tournament, ncaa_seed = if (home) g$home_seed else g$away_seed,
                 ncaa_region = nr$region, ncaa_round = nr$round,
                 result = ifelse(played, ifelse((g$home_score - g$away_score) * sg > 0, "W", "L"), NA),
                 pts = ifelse(played, if (home) g$home_score else g$away_score, NA), opp_pts = ifelse(played, if (home) g$away_score else g$home_score, NA),
                 ot = g$ot %in% TRUE & played, status = off,
                 pre_margin = round(sg * b$pred_margin, 1), pre_wp = round(if (home) b$p_home else 1 - b$p_home, 3), pre_total = round(b$pred_total, 1),
                 line = round(-sg * g$spread, 1), ou = g$total_line,
                 fut_margin = ifelse(played, NA, round(sg * fut_m, 1)), fut_wp = ifelse(played, NA, round(if (home) fut_wp else 1 - fut_wp, 3)),
                 fut_total = ifelse(played, NA, round(fut_t, 1)),
                 wab_game = ifelse(played, round(((g$home_score - g$away_score) * sg > 0) - pb(if (home) g$away_id else g$home_id, sg * game_site(g)), 2), NA),
                 # one book's opening and closing line from this side (as `line`) and this side's and the other side's prices
                 line_open = round(-sg * bk$spread_open, 1), line_close = round(-sg * bk$spread_close, 1),
                 po_self = if (home) bk$home_price_open else bk$away_price_open, po_opp = if (home) bk$away_price_open else bk$home_price_open,
                 pc_self = if (home) bk$home_price_close else bk$away_price_close, pc_opp = if (home) bk$away_price_close else bk$home_price_close)
    }
    rbind(one(TRUE), one(FALSE))
  }))
  sides <- sides[!is.na(sides$id), ]

  tm <- dplyr::bind_rows(lapply(teams[as.character(seasons)], \(t) t[, c("team_id", "team", "conf")]))
  tm <- tm[!duplicated(tm$team_id, fromLast = TRUE), ]
  ab <- tryCatch(fetch_espn_teams(), error = \(e) data.frame(id = integer(), abbr = character(), short = character()))
  teams_out <- data.frame(id = tm$team_id, team = tm$team, conf = tm$conf,
                          abbr = ab$abbr[match(tm$team_id, ab$id)], short = ab$short[match(tm$team_id, ab$id)],
                          logo = sprintf("https://a.espncdn.com/i/teamlogos/ncaa/500/%d.png", tm$team_id),
                          logo_dark = sprintf("https://a.espncdn.com/i/teamlogos/ncaa/500-dark/%d.png", tm$team_id))

  list(ranks = ranks, snaps = snaps, games = sides, teams = teams_out,
       config = list(generated = format(Sys.time(), "%Y-%m-%d %H:%M %Z"), seasons = seasons,
                     live = max(seasons) == current_cbb_season() && !season_final(max(seasons))))
}
