test_that("a snapshot fits only games played before its date and predicts the next window", {
  inp <- prepare_input(toy_games(), as.Date("2025-11-12"), teams, NULL, model_config(), next_date = as.Date("2025-11-20"))
  expect_equal(inp$stan$N_games, 3)
  expect_equal(nrow(inp$upcoming), 2)
  expect_false(anyNA(unlist(inp$stan)))
})

test_that("a preseason snapshot has no games and still builds", {
  inp <- prepare_input(toy_games(), as.Date("2025-11-03"), teams, NULL, model_config())
  expect_equal(inp$stan$N_games, 0)
  expect_equal(inp$stan$N_states, 0)
  expect_equal(nrow(inp$tempo), 3)
})

test_that("the preseason prior blends our rating with Torvik's", {
  prev <- data.frame(team_id = 1:2, prev_dev = c(10, -10), prev_sd = 2)
  tv <- data.frame(team = c("A", "C"), adj_em = c(20, 0))      # centred: +10, -10
  p <- build_prior(prev, tv, teams, model_config(prior_torvik_weight = 0.5))
  expect_equal(p$prev_dev[p$team_id == 1], 10)
  expect_equal(p$prev_dev[p$team_id == 2], -10)                  # ours only
  expect_equal(p$prev_dev[p$team_id == 3], -10)                  # Torvik only
  expect_equal(p$prev_sd[p$team_id == 3], model_config()$prior_sd_default)
})

test_that("snapshot dates: opening night, Mondays, the day after the final", {
  g <- toy_games(); g$played <- TRUE
  d <- snapshot_dates(g, 2026, today = as.Date("2026-10-01"))
  expect_equal(d$kind[1], "preseason")
  expect_equal(d$kind[nrow(d)], "final")
  expect_true(all(is_monday(d$snap_date[d$kind == "weekly"])))
  expect_equal(d$snap_date[nrow(d)], max(g$game_date) + 1)
  expect_true(is.na(d$next_date[nrow(d)]))
  live <- snapshot_dates(g, 2026, today = as.Date("2025-10-20"))
  expect_equal(nrow(live), 1)
  expect_equal(live$kind, "preseason")
  expect_equal(nrow(limit_snaps(d, 2)), 2)
})

test_that("a stray game the day before opening night doesn't start the weekly snapshots", {
  # 2 games on Sunday 2026-11-01, the full slate on Monday 11-02
  g <- toy_games()[c(1, 1, rep(2, 20), 3), ]
  g$game_id <- seq_len(nrow(g)); g$played <- TRUE
  g$game_date <- as.Date(c("2026-11-01", "2026-11-01", rep("2026-11-02", 20), "2026-11-12"))
  d <- snapshot_dates(g, 2027, today = as.Date("2026-11-03"))
  expect_equal(d$snap_date, as.Date(c("2026-11-01", "2026-11-03")))
  expect_equal(d$kind, c("preseason", "live"))
  d <- snapshot_dates(g, 2027, today = as.Date("2026-11-10"))
  expect_equal(d$snap_date[d$kind == "weekly"], as.Date("2026-11-09"))
  expect_equal(d$next_date[1], as.Date("2026-11-09"))            # preseason covers opening week
})

test_that("daily snapshots: every non-Monday game day from DAILY_FIRST, each predicting its own day", {
  g <- toy_games()[rep(1:3, length.out = 26), ]
  g$game_id <- seq_len(nrow(g)); g$played <- TRUE
  # opening slate Mon 2026-11-02 (20 games), then Tue 11-03, Thu 11-05, Mon 11-09, Wed 11-11, Fri 11-13
  g$game_date <- as.Date(c(rep("2026-11-02", 20), "2026-11-03", "2026-11-05", "2026-11-09", "2026-11-11", "2026-11-13", "2026-11-13"))
  d <- snapshot_dates(g, 2027, today = as.Date("2026-11-12"))
  expect_equal(d$snap_date, as.Date(c("2026-11-02", "2026-11-03", "2026-11-05", "2026-11-09", "2026-11-11", "2026-11-12")))
  expect_equal(d$kind, c("preseason", "daily", "daily", "weekly", "daily", "live"))
  expect_equal(d$next_date[d$kind == "daily"], as.Date(c("2026-11-05", "2026-11-09", "2026-11-12")))
  expect_equal(d$next_date[d$kind %in% c("preseason", "weekly")], as.Date(c("2026-11-09", "2026-11-16")))   # unchanged by the daily ones
  # seasons before DAILY_FIRST stay weekly
  g23 <- g; g23$game_date <- g23$game_date - 4 * 365
  expect_false(any(snapshot_dates(g23, DAILY_FIRST - 1L, today = as.Date("2022-11-12"))$kind == "daily"))
})
