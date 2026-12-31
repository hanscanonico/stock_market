# frozen_string_literal: true

# Live tables for article bodies. Each renders nothing when its series has no usable data, so prose must not depend
# on a table being present.
module ArticleDataHelper
  TREND_RULE_YEARS = [2000, 2003, 2005, 2008, 2010, 2012, 2015].freeze

  def article_trailing_returns(*symbols, years: [1, 3, 5, 10, 20, 30])
    article_data_block("trailing_returns", Articles::TrailingReturnsService.call(symbols: symbols, years: years))
  end

  def article_calendar_returns(symbol, from_year: nil)
    article_data_block("calendar_returns", Articles::CalendarReturnsService.call(symbol: symbol, from_year: from_year))
  end

  def article_euro_returns(symbol)
    article_data_block("euro_returns", Articles::CurrencyYearsService.call(symbol: symbol, currency: "EUR"))
  end

  def article_dca_scenarios(symbol, amount:, start_dates:)
    result = Articles::DcaScenariosService.call(symbol: symbol, amount: amount, start_dates: start_dates)
    article_data_block("dca_scenarios", result)
  end

  def article_missed_best_days(symbol, years:, missed: [5, 10, 20, 30], amount: 10_000)
    result = Articles::MissedBestDaysService.call(symbol: symbol, years: years, missed: missed, amount: amount)
    article_data_block("missed_best_days", result)
  end

  def article_yearly_purchases(*symbols)
    plans = symbols.filter_map { |symbol| Articles::YearlyPurchasesService.call(symbol: symbol) }
    article_data_block("yearly_purchases", plans.presence)
  end

  def article_lump_sums(*symbols)
    indexes = symbols.filter_map { |symbol| Articles::LumpSumsService.call(symbol: symbol) }
    article_data_block("lump_sums", indexes.presence)
  end

  def article_lump_sum_years(symbol)
    result = Articles::LumpSumsService.call(symbol: symbol)
    article_data_block("lump_sum_years", result) if result&.chart
  end

  # Each decade with the years it covers, since the first and the last one are not whole.
  def article_lump_sum_decades(indexes)
    first, last = indexes.flat_map { |index| [index.first_start.year, index.last_start.year] }.minmax
    decades = indexes.flat_map { |index| index.decades.keys }.uniq.sort
    decades.index_with { |decade| article_decade(decade, first, last) }
  end

  def article_decade(decade, first, last) = [[decade, first].max, [decade + 9, last].min].uniq.join("–")

  def article_doubling_times(symbol)
    article_data_block("doubling_times", Articles::DoublingTimesService.call(symbol: symbol))
  end

  def article_doubling_rows(result)
    first, last = [result.first_start, result.as_of].map(&:year)
    result.decades.transform_keys { |decade| article_decade(decade, first, last) }
          .merge(t("articles.data.doubling_times.all") => result.overall)
  end

  def article_rebalancing(stocks:, bonds:)
    article_data_block("rebalancing", Articles::RebalancingService.call(stocks: stocks, bonds: bonds))
  end

  def article_gold_share(stocks:, gold:)
    article_data_block("gold_share", Articles::GoldShareService.call(stocks: stocks, gold: gold))
  end

  def article_drawdowns(symbol, since:, threshold: 20)
    result = Articles::DrawdownsService.call(symbol: symbol, since: since, threshold: threshold)
    article_data_block("drawdowns", result)
  end

  def article_fund_falls(*funds, index:, since:)
    article_data_block("fund_falls", Articles::FundFallsService.call(index: index, funds: funds, since: since))
  end

  def article_yearly_duel(name, first, second)
    article_data_block("yearly_duel", Articles::YearlyDuelService.call(first: first, second: second),
                       texts: "articles.data.yearly_duel.#{name}")
  end

  def article_leveraged_years(plain, leveraged, times:)
    result = Articles::LeveragedYearsService.call(plain: plain, leveraged: leveraged, times: times)
    article_data_block("leveraged_years", result)
  end

  def article_band_breaks(symbol, since:)
    article_data_block("band_breaks", Articles::BandBreaksService.call(symbol: symbol, since: since))
  end

  def article_fall_years(fall) = fall.minmax.map(&:year).uniq.join("–")

  def article_fund_label(line, index) = line == index ? t("articles.data.fund_falls.index") : line.series.symbol

  def article_trend_rules(split_year:)
    split = trend_rules&.split(split_year)
    article_data_block("trend_rules", trend_rules, split: split) if split
  end

  def article_claude_record = arena_claude_record(Arena::ClaudePage.build)

  def article_trend_rule_splits = article_data_block("trend_rule_splits", trend_rules)

  # The latest figures follow the session.
  def article_snapshot(*symbols)
    list = LiveQuotes::PriceList.new(Asset.where(symbol: symbols), extended_hours: false)
    article_data_block("snapshot", Articles::SnapshotService.call(symbols: symbols),
                       list: list, latest: list.prices.index_by { |live| live.asset.symbol })
  end

  def live_snapshot_attributes(list)
    live_quotes_attributes("live_snapshot", live_snapshot_path(symbols: list.symbols.join(",")))
  end

  def article_unit(asset)
    { "index" => :points, "interest_rate" => :percent, "foreign_exchange" => :pair }.fetch(asset.category, :price)
  end

  def article_average_crosses(symbol, since:)
    article_data_block("average_crosses", Articles::AverageCrossesService.call(symbol: symbol), year: since)
  end

  # Where each market stands today: under its last golden cross, or under its last death cross.
  def article_cross_states(*symbols)
    states = symbols.filter_map { |symbol| Articles::AverageCrossesService.call(symbol: symbol) }
    article_data_block("cross_states", states.presence)
  end

  def article_cross_label(cross) = t("articles.data.average_crosses.#{cross.golden ? 'golden' : 'death'}")

  def article_adx_crosses(*symbols) = article_cross_outcomes("adx", Articles::AdxCrossesService, symbols)

  def article_stochastic_crosses(*symbols)
    article_cross_outcomes("stochastic", Articles::StochasticCrossesService, symbols)
  end

  def article_rsi_signals(symbol, since:)
    result = Articles::RsiSignalsService.call(symbol: symbol)
    article_data_block("rsi_signals", (result if result&.since(since).present?), year: since)
  end

  def article_vix_years = article_data_block("vix_years", Articles::VixYearsService.call)

  def article_yield_levels = article_data_block("yield_levels", Articles::YieldLevelsService.call)

  def article_margin_close_outs(leverages)
    article_data_block("margin_close_outs", Articles::MarginCloseOutsService.call(leverages: leverages))
  end

  def article_yield_band(row)
    key = { row.from => "under", row.to => "over" }.fetch(nil, "between")
    t("articles.data.yield_levels.#{key}", from: row.from, to: row.to)
  end

  def article_day_trading = article_data_block("day_trading", OvernightReturns::IndexPage.build.markets.presence)

  def article_share(value) = article_percent(value, signed: false, precision: 0)

  def article_level(value, series, unit)
    return "—" if value.nil?

    case unit
    when :percent then grouped_percent(value)
    when :points then article_number(value)
    when :pair then article_number(value, precision: pair_precision(series.currency))
    else article_money(value, series.currency, precision: 2)
    end
  end

  def article_year_label(row)
    row.ytd ? "#{row.year} #{t('articles.data.calendar_returns.ytd')}" : row.year.to_s
  end

  def article_missed_days_label(count)
    return t("articles.data.missed_best_days.all_days") if count.zero?

    t("articles.data.missed_best_days.missed", count: count)
  end

  def article_trend_rule_label(row)
    return t("articles.data.trend_rules.hold") if row.fast.nil?

    t("articles.data.trend_rules.#{row.on_price? ? 'price' : 'averages'}", fast: row.fast, slow: row.slow)
  end

  def article_recovery_label(episode)
    episode.recovered? ? article_short_date(episode.recovery_date) : t("articles.data.drawdowns.ongoing")
  end

  private

  def trend_rules
    Articles::TrendRulesService.call(symbol: "^SP500TR", cash: "^IRX", years: TREND_RULE_YEARS)
  end

  def article_cross_outcomes(indicator, service, symbols)
    markets = symbols.filter_map { |symbol| service.call(symbol: symbol) }
    article_data_block("cross_outcomes", markets.presence, indicator: indicator)
  end

  def article_data_block(name, result, **locals)
    return if result.nil?

    render("articles/data/#{name}", result: result, **locals)
  end
end
