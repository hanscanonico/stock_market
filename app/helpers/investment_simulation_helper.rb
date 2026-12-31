# frozen_string_literal: true

# Writes its figures in the way of the page's language, as the guides that lead here do.
module InvestmentSimulationHelper
  SIMULATION_YEARS = [1, 5, 10, 20].freeze
  OUTCOME_ROWS = %i[invested value gain return].freeze
  AFTER_INFLATION_ROWS = %i[real_invested real_return].freeze
  DETAIL_ROWS = %i[purchases quantity average_price price].freeze

  def simulation_period_buttons
    safe_join(SIMULATION_YEARS.map do |years|
      period = { quick_select_start_date_param: years.years.ago.to_date, quick_select_end_date_param: Date.current }
      tag.button(t("periods.#{years}Y"), type: "button", class: "btn btn-outline btn-sm",
                                         data: { action: "quick-select#select", **period.transform_values(&:iso8601) })
    end)
  end

  def simulation_frequencies
    Investments::SimulationPage::FREQUENCIES.map { |frequency| [t("investment_simulations.form.#{frequency}"), frequency] }
  end

  def simulation_error(sim)
    t("investment_simulations.errors.#{sim.error}",
      name: sim.unbuyable_asset&.processed_name, symbol: sim.unbuyable_asset&.symbol,
      most: article_number(Investments::SimulationPage::MOST, precision: 0))
  end

  def simulation_outcome(sim) = sim.compared? ? outcome_of_two(sim) : outcome_of_one(sim)

  # "+$27,592 (+115.0%) on $24,000 invested"
  def simulation_gain(side)
    t("investment_simulations.outcome.gain_html", **%i[gain return invested].index_with { simulation_figure(it, side) })
  end

  # "Waiting each time for a price 10% below the highest so far would have left you with 2.1% less."
  def simulation_waiting(sim)
    change = sim.waiting_change&.round(1) or return
    key = { -1 => "less", 0 => "same", 1 => "more" }[change <=> 0]
    t("investment_simulations.waiting.#{key}", fall: waiting_plan_fall,
                                               change: article_percent(change.abs, signed: false))
  end

  def waiting_plan_fall = article_percent(Investments::WaitingPlanService::FALL_PERCENT, precision: 0, signed: false)

  # "In November 2026 dollars: $26,312 put in, $51,592 at the end, +96.1% after inflation."
  def simulation_after_inflation(sim)
    side = sim.sides.first
    real = side.after_inflation or return
    t("investment_simulations.after_inflation.#{simulation_dollars(real)}_html",
      month: month_and_year(real.month), invested: simulation_money(real.invested, side.asset),
      value: simulation_money(real.value, side.asset), return: simulation_figure(:real_return, side))
  end

  # Each row's title, then its figure for every asset. One asset alone has its outcome above the chart.
  def simulation_rows(sim)
    outcome = [*OUTCOME_ROWS, *(AFTER_INFLATION_ROWS if sim.after_inflations.any?)] if sim.compared?
    rows = [*outcome, *DETAIL_ROWS]
    rows -= [:purchases] if sim.once?
    figures = rows.map { |row| [simulation_row_title(row, sim), sim.sides.map { |side| simulation_figure(row, side) }] }
    [(simulation_start_row(sim) if sim.starts_apart?), *figures].compact
  end

  # What the figures don't say by themselves.
  def simulation_notes(sim)
    indexes = sim.sides.map(&:asset).select(&:leaves_out_dividends?).map(&:common_name)
    [*sim.stopped_by.map { retired_notice(it) },
     (t("investment_simulations.notes.two_currencies") if sim.two_currencies?),
     (t("investment_simulations.notes.futures") if sim.futures?),
     (t("investment_simulations.notes.index", count: indexes.size, names: indexes.to_sentence) if indexes.any?),
     *simulation_inflation_notes(sim)].compact
  end

  def simulation_price(asset, value)
    decimals = price_decimals(asset, value)
    return article_number(value, precision: decimals) if asset.category == "index"

    article_money(value, asset.currency_or_usd, precision: decimals)
  end

  def live_simulation_attributes(sim)
    return {} if sim.live_prices.symbols.empty?

    live_quotes_attributes("live_simulation", live_simulation_path(holdings: Investments::LiveSimulation.sign(sim)))
  end

  private

  # "$200 a month in the S&P 500 (SPY) since December 2016 would be worth $51,592 today."
  def outcome_of_one(sim)
    side = sim.sides.first
    t("investment_simulations.outcome.#{simulation_tense(sim)}_html",
      plan: simulation_plan(sim, [side]), asset: simulation_asset_link(side.asset),
      start: simulation_moment(sim, side.result[:start_date]), date: simulation_date(sim.ended_on),
      value: simulation_money(side.result[:final_value], side.asset))
  end

  # "$200 a month since December 2016 would have returned 459.2% in Bitcoin and 122.4% in Apple."
  def outcome_of_two(sim)
    first, second = ranked = sim.ranked_sides
    start, other_start = ranked.map { simulation_moment(sim, it.result[:start_date]) }
    t("investment_simulations.outcome.#{'apart_' if sim.starts_apart?}compared_#{simulation_tense(sim)}_html",
      plan: simulation_plan(sim, ranked), start: start, other_start: other_start,
      end: simulation_moment(sim, sim.ended_on),
      first: simulation_asset_link(first.asset), best: simulation_return(first),
      second: simulation_asset_link(second.asset), other: simulation_return(second))
  end

  def simulation_inflation_notes(sim)
    real = sim.after_inflations
    no_index = t("investment_simulations.after_inflation.dollars_only") if sim.without_inflation.any?
    return [no_index] if real.empty?

    unpublished = real.find(&:unpublished)&.then do |late|
      t("investment_simulations.after_inflation.unpublished", month: month_and_year(late.month))
    end
    source = consumer_prices_source(read_on: real.first.read_on, skipped: real.flat_map(&:skipped).uniq.sort)
    [no_index, unpublished, source]
  end

  # Those of the month valued, or of today past the last month published.
  def simulation_dollars(real) = real.unpublished ? "today" : "month"

  def simulation_tense(sim) = sim.ended_on ? "past" : "today"

  # A plan is told by its months, a single purchase by its day.
  def simulation_moment(sim, date) = sim.once? ? simulation_day(date) : simulation_month(date)
  def simulation_day(date) = (t("investment_simulations.outcome.day", date: simulation_date(date)) if date)

  # "$200 a month", or "$200 or €200 a month" for two currencies.
  def simulation_plan(sim, sides)
    amounts = sides.map { |side| simulation_money(sim.amount, side.asset) }.uniq
    t("investment_simulations.outcome.#{sim.frequency}",
      amount: amounts.to_sentence(two_words_connector: t("investment_simulations.outcome.either")))
  end

  # A plan buys on the same day of each month, whether an exchange is open or not.
  def simulation_start_row(sim)
    dates = sim.sides.map { |side| side.result[:start_date] }
    return [t("investment_simulations.figures.bought_on"), dates.map { simulation_date(it) }] if sim.once?

    [t("investment_simulations.figures.start"), dates.map { simulation_month(it) }]
  end

  def simulation_row_title(row, sim)
    row = :price_paid if row == :average_price && sim.once?
    return simulation_real_invested_title(sim.after_inflations.first) if row == :real_invested
    return t("investment_simulations.figures.#{row}") unless %i[value price].include?(row)

    t("investment_simulations.figures.#{row}_#{simulation_tense(sim)}", date: simulation_date(sim.ended_on))
  end

  def simulation_real_invested_title(real)
    t("investment_simulations.figures.real_invested_#{simulation_dollars(real)}", month: month_and_year(real.month))
  end

  def simulation_figure(row, side)
    result = side.result
    case row
    when :invested then simulation_money(result[:total_invested], side.asset)
    when :value then simulation_money(result[:final_value], side.asset)
    when :gain then simulation_change(result[:gain_loss], simulation_signed_money(result[:gain_loss], side.asset))
    when :return then simulation_change(result[:gain_loss_percent], article_percent(result[:gain_loss_percent]))
    when :purchases then article_number(result[:investment_count], precision: 0)
    when :quantity then simulation_quantity(result[:total_shares])
    when :average_price then simulation_price(side.asset, result[:average_price])
    when :price then render("investment_simulations/price", side: side)
    when :real_invested, :real_return then simulation_real_figure(row, side)
    end
  end

  # The return is rounded as shown, so that its colour matches its sign.
  def simulation_real_figure(row, side)
    real = side.after_inflation or return "—"
    return simulation_money(real.invested, side.asset) if row == :real_invested

    change = real.gain_percent.round(1)
    simulation_change(change, article_percent(change))
  end

  def simulation_change(value, text) = tag.span(text, class: change_direction(value))

  def simulation_signed_money(value, asset)
    sign = { "positive" => "+", "negative" => ArticlesHelper::MINUS }[change_direction(value)]
    "#{sign}#{simulation_money(value.abs, asset)}"
  end

  def simulation_return(side) = article_percent(side.result[:gain_loss_percent], signed: false)

  # Cents only on amounts that they tell apart: $24,000, but $450.06.
  def simulation_money(value, asset)
    precision = value >= Investments::SimulationFigures::WHOLE_FROM || value == value.round ? 0 : 2
    article_money(value, asset.currency_or_usd, precision: precision)
  end

  def simulation_quantity(value) = arena_quantity(value, precision: value >= 1_000 ? 0 : 4)

  def simulation_asset_link(asset)
    link_to_instrument(asset.symbol, asset.name_in_text, data: { turbo_frame: "_top" })
  end

  def simulation_month(date) = (month_and_year(date) if date)
  def simulation_date(date) = (l(date, format: t("articles.data.format.long_date")) if date)
end
