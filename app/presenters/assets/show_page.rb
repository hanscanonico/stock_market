# frozen_string_literal: true

module Assets
  class ShowPage
    extend Forwardable

    SEO_DESCRIPTION_LENGTH = 155
    GUIDES_SHOWN = 4
    VOLUME_SHARE = 0.02
    DIVIDEND_CATEGORIES = %w[stock etf].freeze
    NARROW_RANGE = 0.1
    OWN_AXES = { "interest_rate" => "rate_axis", "index" => "index_axis" }.freeze
    ELIDING_INITIAL = /\A[aeiouhàâäéèêëîïôöùûü]/i # French "de" → "d'" before a vowel or mute h

    def self.build(window:)
      new(window: window)
    end

    def_delegators :@window, :asset, :asset_values, :start_date, :end_date,
                   :compare_with_symbol, :comparison_asset, :comparison_asset_values,
                   :display_currency, :available_currencies,
                   :converted_asset_values, :converted_comparison_values, :chart_data, :chart_params

    def initialize(window:)
      @window = window
    end

    def comparison_choices = [comparison_asset].compact

    # A comparison without conversion leaves the display currency empty.
    def price_currency = display_currency || asset.currency

    def convertible? = !asset.rate? && available_currencies.size > 1

    def asset_daily_change
      return @asset_daily_change if defined?(@asset_daily_change)

      @asset_daily_change = asset.daily_change
    end

    def asset_change_positive = asset_daily_change && asset_daily_change >= 0

    def year_range
      return @year_range if defined?(@year_range)

      @year_range = Assets::YearRange.for(asset)
    end

    def year_range_closes_key
      DIVIDEND_CATEGORIES.include?(asset.category) ? :adjusted_closes : :closes
    end

    def currency_options
      options = available_currencies.map { |c| ["#{ApplicationHelper::CURRENCY_UNITS.fetch(c, c)} #{c}", c] }
      comparison_asset ? [[I18n.t("assets.show.date_filter.native_currencies"), ""], *options] : options
    end

    def chart_options
      @chart_options ||= Charts::OptionsBuilderService.call(
        title: chart_title, y_axis_label: y_axis_label, number_format: number_format
      )
    end

    def why_no_chart
      return if asset_values.any?
      return I18n.t("assets.show.no_chart.never_priced", name: asset.processed_name) unless ever_priced?
      return I18n.t("assets.show.no_chart.reversed") if start_date && end_date && start_date > end_date

      first, last = priced_between.map { |date| I18n.l(date, format: :session) }
      I18n.t("assets.show.no_chart.other_period", symbol: asset.symbol, first: first, last: last)
    end

    def ever_priced? = priced_between.any?

    def comparison_stats
      return unless comparison_asset && converted_comparison_values.present?

      @comparison_stats ||= Assets::ComparisonStatsService.call(
        main_asset_values: converted_asset_values, comparison_asset_values: converted_comparison_values
      )
    end

    def comparing_rates? = asset.rate? && comparison_asset&.rate?

    def rate_comparison
      @rate_comparison ||= Assets::RateComparison.new(
        main_values: asset_values, comparison_values: comparison_asset_values
      )
    end

    def price_stats
      return unless converted_asset_values.size > 1

      @price_stats ||= Assets::Value.price_stats(converted_asset_values)
    end

    # Not "any": rates have a few stray volumes in 2005, and some indexes had real ones until their source stopped.
    def volume? = asset_values.count { |value| value.volume.positive? } > asset_values.size * VOLUME_SHARE

    def returns_strip
      return @returns_strip if defined?(@returns_strip)

      @returns_strip = Assets::ReturnsStripService.call(
        asset: asset, source_currency: asset.currency, target_currency: price_currency
      )
    end

    def about_text
      return @about_text if defined?(@about_text)

      @about_text = asset.description_for(I18n.locale)&.body
    end

    def about_title
      return I18n.t("assets.show.about.title_unnamed") if Asset.translated_name(asset.symbol)

      name = asset.processed_name
      key = name.match?(ELIDING_INITIAL) ? "assets.show.about.title_elided" : "assets.show.about.title"
      I18n.t(key, name: name)
    end

    def about_paragraphs
      about_text.to_s.split(/\n\s*\n/).map(&:strip).compact_blank
    end

    def fate_notice
      fate = Asset.fate_for(asset.symbol)
      fate && I18n.t("assets.show.fate.#{fate.kind}", name: asset.name, year: fate.year)
    end

    def guides
      @guides ||= Article.mentioning(asset.symbol).first(GUIDES_SHOWN)
    end

    def testable?
      return @testable if defined?(@testable)

      @testable = Arena::UniverseService.assets.exists?(asset.id)
    end

    def strategy_tests
      return @strategy_tests if defined?(@strategy_tests)

      @strategy_tests = StrategyTests.for(asset)
    end

    def claude_picks
      return @claude_picks if defined?(@claude_picks)

      @claude_picks = ClaudePicks.for(asset)
    end

    def strategy_test_params
      { template: Arena::RuleTemplate.for_one_asset.key, config: { symbols: [asset.symbol] } }
    end

    def comparable?
      return @comparable if defined?(@comparable)

      @comparable = Comparisons::Pair.assets.exists?(asset.id)
    end

    def popular_pairs
      @popular_pairs ||= Comparisons::Pair.popular_with(asset.symbol)
    end

    def related_instruments
      @related_instruments ||= Assets::RelatedInstrumentsService.call(asset: asset)
    end

    def seo_description
      return about_text.squish.truncate(SEO_DESCRIPTION_LENGTH, separator: " ") if about_text

      I18n.t("seo.asset.description", name: asset.processed_name, symbol: asset.symbol)
    end

    def data_points_count
      asset_values.size
    end

    def delta_css_class
      asset_change_positive ? "is-positive" : "is-negative"
    end

    def delta_arrow
      asset_change_positive ? "▲" : "▼"
    end

    def price_date
      asset.current_price_date
    end
    alias delta_date price_date

    # Lets the view skip empty draggable wrappers (e.g. no returns data, or no active comparison).
    def block_visible?(key)
      case key.to_s
      when "returns" then returns_strip.present?
      when "comparison" then comparison_asset.present? && comparison_asset_values.present? && comparison_stats.present?
      else true
      end
    end

    def chart_heading = I18n.t(asset.rate? ? "instrument_prices.chart.rate_heading" : "assets.show.price_chart")

    def return_change(cell) = cell[asset.rate? ? :difference : :value].round(2)

    private

    def priced_between
      @priced_between ||= asset.asset_values.pick("MIN(date)", "MAX(date)").compact
    end

    def chart_title
      title = I18n.t("instrument_prices.chart.#{asset.rate? ? 'rate_title' : 'title'}", symbol: asset.symbol)
      compared? ? "#{title} vs #{comparison_asset.symbol}" : title
    end

    # Without a price of the other asset in the period, the chart draws this one alone.
    def compared? = comparison_asset && comparison_asset_values.present?

    # Converted into another currency, an index is an amount of money again.
    def own_axis = (OWN_AXES[asset.category] if price_currency == asset.currency)

    def y_axis_label
      return I18n.t("instrument_prices.chart.#{comparing_rates? ? 'rate_axis' : 'comparison_axis'}") if compared?

      unit = ApplicationHelper::CURRENCY_UNITS.fetch(price_currency, price_currency)
      I18n.t("instrument_prices.chart.#{own_axis || 'price_axis'}", unit: unit)
    end

    def number_format
      return Charts::NumberFormat::PERCENT if compared? || asset.rate?
      return Charts::NumberFormat::PLAIN if own_axis

      Charts::NumberFormat.money(price_currency || "USD", decimals: price_decimals)
    end

    def price_decimals
      return 2..(fine_prices? ? ApplicationHelper::SUB_DOLLAR_PRECISION : 2) unless asset.category == "foreign_exchange"

      digits = InstrumentPricesHelper::SMALL_UNIT_PRECISION.fetch(price_currency, InstrumentPricesHelper::PAIR_PRECISION)
      digits..digits
    end

    # Under one unit, or where two decimals would write neighbouring marks of the axis alike.
    def fine_prices?
      closes = converted_asset_values.map(&:close)
      closes.any? && (closes.last < 1 || closes.max - closes.min < NARROW_RANGE)
    end
  end
end
