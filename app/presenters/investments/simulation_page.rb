# frozen_string_literal: true

module Investments
  # Rate limiting and guest tracking are side effects and stay in the controller.
  class SimulationPage
    include SimulationFigures
    include CachedRead

    PARAMS = %i[asset_symbol comparison_asset_symbol amount frequency start_date end_date].freeze
    FREQUENCIES = %w[once monthly yearly].freeze
    MOST = 1_000_000_000

    # What the page opens on. Each of these also stands in for a parameter that an address leaves out.
    EXAMPLE = { amount: "200", frequency: "monthly" }.freeze
    EXAMPLE_ASSETS = { en: "SPY", fr: "IWDA.AS" }.freeze # a fund that readers can buy, in their currency
    EXAMPLE_LENGTH = 10.years

    def self.build(params:)
      new(params: params)
    end

    attr_reader :asked

    def initialize(params:)
      @asked = params.permit(*PARAMS).to_h.symbolize_keys
      @params = { asset_symbol: EXAMPLE_ASSETS.fetch(I18n.locale), **EXAMPLE, **@asked }
    end

    # The example is no simulation of the visitor's: it counts in no limit.
    def asked? = @asked.any?

    # The picture shows the example, not a simulation that somebody shares.
    def share_card = ("simulator" unless asked?)

    # The same for every address that asks for the same simulation.
    def fingerprint
      Digest::SHA256.hexdigest([asset&.symbol, comparison_asset&.symbol, *terms.values].to_json).first(8)
    end

    def typed_amount = @params[:amount]

    # Nil unless it is one that can be simulated.
    def amount
      typed = Float(typed_amount, exception: false)
      typed if typed&.positive? && typed <= MOST
    end

    def frequency = FREQUENCIES.include?(@params[:frequency]) ? @params[:frequency] : EXAMPLE[:frequency]

    # Nil for a date left blank in the form, which is an error.
    def start_date
      return @start_date if defined?(@start_date)

      @start_date = start_for(end_date)
    end

    def asked_end_date
      @asked_end_date ||= [parse_date(@params[:end_date]) || Date.current, Date.current].min
    end

    # A stock that is gone can't be bought after its last close, nor be worth anything "today".
    def end_date
      @end_date ||= begin
        second_end = last_close_if_gone(comparison_asset) unless second_gone_before_start?
        [first_end_date, second_end].compact.min
      end
    end

    def ended_on = (end_date unless end_date == Date.current)

    def asset
      return @asset if defined?(@asset)

      @asset = find_asset(:asset_symbol)
    end

    def comparison_asset
      return @comparison_asset if defined?(@comparison_asset)

      @comparison_asset = find_asset(:comparison_asset_symbol).then { |other| other unless other == asset }
    end

    def result
      return @result if defined?(@result)

      @result = if asset && !unbuyable_asset
                  asked? ? simulate : example
                end
    end

    def error
      return if result || !asked?

      asset_error || (:no_amount unless amount) || period_error || :no_data
    end

    def unbuyable_asset
      return @unbuyable_asset if defined?(@unbuyable_asset)

      @unbuyable_asset = [asset, comparison_asset].compact.find { |chosen| Asset.buyable.exclude?(chosen) }
    end

    # Those of a simulation that runs up to today. An earlier end keeps its close.
    def live_prices
      @live_prices ||= LiveQuotes::PriceList.new(ended_on ? [] : [asset, comparison_asset].compact.reject(&:retired?),
                                                 extended_hours: false)
    end

    # The axis has no unit for two currencies: each line has its own.
    def chart_data
      data = result[:chart_data]
      return data unless two_currencies?

      formats = %i[portfolio_value compared_value].zip(sides.map { money_format(it) }).to_h
      data.merge(datasets: data[:datasets].map { |line| line.merge(format: formats[line[:key]]) })
    end

    # A weekend alone buys at the close before it, and has no day to draw.
    def drawn? = chart_data[:labels].any?

    def chart_options
      Charts::OptionsBuilderService.call(number_format: chart_format, begin_at_zero: true, enable_zoom: false)
    end

    def chart_label
      I18n.t("investment_simulations.chart.label", names: sides.map { it.asset.common_name }.to_sentence)
    end

    def chart_units
      return unless two_currencies?

      units = sides.map do |side|
        unit = ApplicationController.helpers.currency_unit(side.asset.currency_or_usd)
        I18n.t("investment_simulations.chart.unit", name: side.asset.common_name, unit: unit)
      end
      units.join(", ")
    end

    # Chosen to compare with, but without a price in the period.
    def left_out = (comparison_asset unless compared?)

    def stopped_by = sides.map(&:asset).select { end_date < asked_end_date && last_close_if_gone(it) == end_date }

    # Unknown, or the first asset again.
    def second_refused? = @params[:comparison_asset_symbol].present? && comparison_asset.nil?

    def futures? = sides.any? { |side| side.asset.category == "commodity" }

    private

    def asset_error
      return :no_asset unless asset
      return unless unbuyable_asset

      unbuyable_asset.rate? ? :rate : :not_buyable
    end

    def period_error
      return :no_start_date unless start_date
      return :start_in_future if start_date.future?

      :start_after_end if start_date > asked_end_date
    end

    def start_for(end_on) = @params.key?(:start_date) ? parse_date(@params[:start_date]) : end_on - EXAMPLE_LENGTH
    def first_end_date = [asked_end_date, last_close_if_gone(asset)].compact.min
    def last_close_if_gone(chosen) = (chosen.current_price_date if chosen&.retired?)

    # A second asset gone before the start has no price in the period, not even its last close.
    def second_gone_before_start?
      last = last_close_if_gone(comparison_asset)
      start = start_for(first_end_date)
      last.present? && start.present? && last < start
    end

    # The same for everybody until new prices are stored, except for the current price.
    def example
      closes = cache_read("example_plan", asset.cache_fingerprint, end_date, I18n.locale) { calculate(asset) }
      price = current_price_of(asset)
      return closes unless closes && price

      position = closes[:position].with(price: price)
      closes.merge(position: position, **position.figures)
    end

    def simulate
      main_result = calculate(asset, current_price: current_price_of(asset))
      return main_result unless main_result && comparison_asset && !second_gone_before_start?

      SimulationComparisonService.call(main_result: main_result, comparison_asset: comparison_asset, **terms,
                                       current_price: current_price_of(comparison_asset))
    end

    def calculate(simulated, current_price: nil)
      SimulationCalculatorService.call(asset: simulated, **terms, current_price: current_price,
                                       with_waiting: comparison_asset.nil?)
    end

    def terms = { amount: amount, start_date: start_date, end_date: end_date, frequency: frequency }

    def current_price_of(shown)
      live = live_prices.price_of(shown)
      live.price if live&.ahead_of_closes?
    end

    def chart_format
      two_currencies? ? Charts::NumberFormat::PLAIN : money_format(sides.first)
    end

    def money_format(side)
      decimals = side.result[:final_value] < WHOLE_FROM ? 2 : 0
      Charts::NumberFormat.money(side.asset.currency_or_usd, decimals: decimals..decimals)
    end

    def find_asset(param)
      symbol = @params[param].presence
      Asset.find_by_symbol(SymbolsNames::Successors.current(symbol)) if symbol
    end

    def parse_date(value)
      Date.parse(value) if value.present?
    rescue ArgumentError
      nil
    end
  end
end
