# frozen_string_literal: true

# Writes its figures in the way of the page's language, as the guides that lead here do.
module InvestmentSimulationHelper
  SIMULATION_YEARS = [1, 5, 10, 20].freeze
  OUTCOME_ROWS = %i[invested value gain return].freeze
  DETAIL_ROWS = %i[purchases quantity average_price price].freeze
  SINGLE_PURCHASE_TITLES = { start: :bought_on, average_price: :price_paid }.freeze

  def simulation_period_buttons
    safe_join(SIMULATION_YEARS.map do |years|
      period = { quick_select_start_date_param: years.years.ago.to_date, quick_select_end_date_param: Date.current }
      tag.button(t("periods.#{years}Y"), type: "button", class: "btn btn-outline btn-sm",
                                         data: { action: "quick-select#select", **period.transform_values(&:iso8601) })
    end)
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

  # Each row's title, then its figure for every asset. One asset alone has its outcome above the chart.
  def simulation_rows(sim)
    rows = [(:start if sim.starts_apart?), *(OUTCOME_ROWS if sim.compared?), *DETAIL_ROWS].compact
    rows -= [:purchases] if sim.once?
    rows.map { |row| [simulation_row_title(row, sim), sim.sides.map { |side| simulation_figure(row, side) }] }
  end

  # What the figures don't say by themselves.
  def simulation_notes(sim)
    indexes = sim.sides.map(&:asset).select(&:leaves_out_dividends?).map(&:common_name)
    [(t("investment_simulations.notes.two_currencies") if sim.two_currencies?),
     (t("investment_simulations.notes.futures") if sim.futures?),
     (t("investment_simulations.notes.index", names: indexes.to_sentence) if indexes.any?)].compact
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

  # "$200 a month in SPY since December 2016 would be worth $51,592 today."
  def outcome_of_one(sim)
    side = sim.sides.first
    t("investment_simulations.outcome.#{simulation_tense(sim)}_html",
      plan: simulation_plan(sim, [side]), asset: simulation_asset_link(side.asset),
      start: simulation_moment(sim, side.result[:start_date]), date: simulation_date(sim.ended_on),
      value: simulation_money(side.result[:final_value], side.asset))
  end

  # "$200 a month since December 2016 would have returned 459.2% in Bitcoin and 115.0% in SPY."
  def outcome_of_two(sim)
    first, second = ranked = sim.ranked_sides
    t("investment_simulations.outcome.compared_#{simulation_tense(sim)}_html",
      plan: simulation_plan(sim, ranked),
      start: simulation_moment(sim, ranked.map { it.result[:start_date] }.min),
      end: simulation_moment(sim, sim.ended_on),
      first: simulation_asset_link(first.asset), best: simulation_return(first),
      second: simulation_asset_link(second.asset), other: simulation_return(second))
  end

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

  def simulation_row_title(row, sim)
    row = SINGLE_PURCHASE_TITLES.fetch(row, row) if sim.once?
    return t("investment_simulations.figures.#{row}") unless %i[value price].include?(row)

    t("investment_simulations.figures.#{row}_#{simulation_tense(sim)}", date: simulation_date(sim.ended_on))
  end

  def simulation_figure(row, side)
    result = side.result
    case row
    when :start then simulation_start(result)
    when :invested then simulation_money(result[:total_invested], side.asset)
    when :value then simulation_money(result[:final_value], side.asset)
    when :gain then simulation_change(result[:gain_loss], simulation_signed_money(result[:gain_loss], side.asset))
    when :return then simulation_change(result[:gain_loss_percent], article_percent(result[:gain_loss_percent]))
    when :purchases then article_number(result[:investment_count], precision: 0)
    when :quantity then simulation_quantity(result[:total_shares])
    when :average_price then simulation_price(side.asset, result[:average_price])
    when :price then render("investment_simulations/price", side: side)
    end
  end

  def simulation_start(result)
    result[:frequency] == :once ? simulation_date(result[:start_date]) : simulation_month(result[:start_date])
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
    link_to_instrument(asset.symbol, asset.common_name, data: { turbo_frame: "_top" })
  end

  def simulation_month(date) = (month_and_year(date) if date)
  def simulation_date(date) = (l(date, format: t("articles.data.format.long_date")) if date)
end
