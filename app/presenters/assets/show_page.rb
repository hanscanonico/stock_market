# frozen_string_literal: true

module Assets
  class ShowPage
    extend Forwardable

    SHORT_ABOUT = 155
    GUIDES_SHOWN = 4
    VOLUME_SHARE = 0.02
    DAYS_IN_PAGE = 400
    OWN_UNITS = { "interest_rate" => "rate", "index" => "index" }.freeze
    ELIDING_INITIAL = /\A[aeiouhàâäéèêëîïôöùûü]/i # French "de" → "d'" before a vowel or mute h

    attr_reader :range

    # Dates of the visitor's own count more than the +range+, a key of ChartRange.
    def self.build(window:, range: nil)
      new(window: window, range: range)
    end

    def_delegators :@window, :asset, :asset_values, :first_and_last_bars, :start_date, :end_date,
                   :compare_with_symbol, :comparison_asset, :comparison_asset_values,
                   :display_currency, :available_currencies,
                   :converted_asset_values, :converted_comparison_values, :chart_data, :chart_params, :compared?

    def initialize(window:, range: nil)
      @window = @asked = window
      open_on(range) if range && start_date.nil? && end_date.nil?
    end

    def comparison_choices = [comparison_asset].compact

    def share_picture = (SharePictures::InstrumentPicture.new(asset: asset) if asset.current_price_date)

    # A comparison without conversion leaves the display currency empty.
    def price_currency = display_currency || asset.currency

    def convertible? = !asset.rate? && available_currencies.size > 1

    # The currencies on offer depend on the dates of the chart, themselves counted from the newest price.
    def live_price = @live_price ||= newest_price.in(chosen_currency)

    def currency_options
      options = available_currencies.map { |c| ["#{ApplicationHelper::CURRENCY_UNITS.fetch(c, c)} #{c}", c] }
      comparison_asset ? [[I18n.t("assets.show.date_filter.native_currencies"), ""], *options] : options
    end

    def chart_options
      @chart_options ||= Charts::OptionsBuilderService.call(number_format: number_format)
    end

    def why_no_chart
      return if @window.bar_count.positive?
      return I18n.t("assets.show.no_chart.never_priced", name: asset.processed_name) unless ever_priced?
      return I18n.t("assets.show.no_chart.reversed") if start_date && end_date && start_date > end_date

      first, last = priced_between.map { |date| I18n.l(date, format: :session) }
      I18n.t("assets.show.no_chart.other_period", symbol: asset.symbol, first: first, last: last)
    end

    def ever_priced? = priced_between.any?

    # Thousands of days would hold the page back.
    def chart_in_page? = @window.bar_count <= DAYS_IN_PAGE

    def compared_assets = [asset, comparison_asset]
    def charted_assets = compared? ? compared_assets : [asset]
    def comparing_rates? = asset.rate? && comparison_asset&.rate?

    def shared_period
      Comparisons::SharedPeriod.between(converted_asset_values, converted_comparison_values) if compared?
    end

    def price_stats
      @price_stats ||= Assets::Value.price_stats(first_and_last_bars)
    end

    # The strip of returns gives that of its own periods, except for the whole history.
    def change_untold? = range.nil? || range.key == ChartRange::ALL

    # Not "any": rates have a few stray volumes in 2005, and some indexes had real ones until their source stopped.
    def volume? = @window.traded_bar_count > @window.bar_count * VOLUME_SHARE

    def converted? = price_currency != asset.currency
    def chosen_currency = (price_currency if converted?)

    # Two assets may never have had a price on the same day: the returns are then those of this one.
    def returns_compared? = comparison_asset && shared_sessions.dates.any?

    # Said over the returns, unless each is in its asset's own.
    def returns_currency = returns_compared? ? display_currency : (price_currency if converted?)

    # A comparison would need both prices of the same moment, and a conversion a current exchange rate.
    def live? = !(returns_compared? || converted?)
    def charted_price = (live_price if live? && !end_date&.past?)

    def returns_strip
      @returns_strip ||= if live?
                           live_price.returns_strip
                         else
                           compared_returns(currency: display_currency) || converted_returns
                         end
    end

    def returns? = Array(returns_strip).pluck(:available).any?

    # The live updates redraw the cells whose id starts with live_.
    def return_id(cell) = "#{'live_' if live?}return_#{cell[:key]}"
    def current_range?(key) = range&.key == key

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

    def more_about = about_paragraphs.drop(1)

    def fate_notice
      fate = Asset.fate_for(asset.symbol)
      fate && I18n.t("assets.show.fate.#{fate.kind}", name: asset.name, year: fate.year)
    end

    def guides
      @guides ||= Article.mentioning(asset.symbol).first(GUIDES_SHOWN)
    end

    def record_days = RecordDays.find(asset.symbol)
    def drawdowns = Drawdowns::ShowPage.find(asset.symbol)

    def dogs_of_the_dow
      return @dogs_of_the_dow if defined?(@dogs_of_the_dow)

      @dogs_of_the_dow = DogsOfTheDow::IndexPage.year_of(asset.symbol)
    end

    def after_ipo
      return @after_ipo if defined?(@after_ipo)

      @after_ipo = Ipos::IndexPage.place_of(asset.symbol)
    end

    def alertable? = !asset.retired?

    def strategy_tests
      return @strategy_tests if defined?(@strategy_tests)

      @strategy_tests = StrategyTests.for(asset)
    end

    def highlights
      return unless current?

      Highlights.new(asset: asset, returns: newest_price.returns_strip, tests: strategy_tests).then { it if it.any? }
    end

    def yearly_returns
      return @yearly_returns if defined?(@yearly_returns)

      @yearly_returns = YearlyReturns.for(asset)
    end

    def alert_example
      return @alert_example if defined?(@alert_example)

      @alert_example = (PriceAlerts::Example.on(asset) if current?)
    end

    def claude_picks
      return @claude_picks if defined?(@claude_picks)

      @claude_picks = ClaudePicks.for(asset)
    end

    # Nil for an asset that no strategy can trade.
    def strategy_test_params
      return @strategy_test_params if defined?(@strategy_test_params)

      testable = Arena::UniverseService.assets.exists?(asset.id)
      @strategy_test_params = (if testable
                                 { template: Arena::RuleTemplate.for_one_asset.key,
                                   config: { symbols: [asset.symbol] } }
                               end)
    end

    def comparable?
      return @comparable if defined?(@comparable)

      @comparable = Comparisons::Pair.assets.exists?(asset.id)
    end

    def popular_pairs
      @popular_pairs ||= Comparisons::Pair.popular_with(asset.symbol)
    end

    def asset_groups = [StockGroup, EtfGroup].flat_map { |groups| groups.with(asset.symbol) }

    def peers = @peers ||= asset.asset_peers.closest_first.includes(:peer).to_a

    # At their last close, as the correlations are: nothing here follows the live prices.
    def peer_prices = LiveQuotes::PriceList.new(peers.map(&:peer), live: false, yearly: true)

    def related_instruments
      @related_instruments ||= Assets::RelatedInstrumentsService.call(asset: asset)
    end

    def search_texts = @search_texts ||= SearchTexts.new(asset, first_year: priced_between.first&.year)

    def short_about
      about_text ? about_text.squish.truncate(SHORT_ABOUT, separator: " ") : search_texts.description
    end

    def indicator_params = chart_params.slice(:start_date, :end_date, :display_currency)

    # Those of a period stay out of the form, which would take them for the visitor's own.
    def chosen_dates = [@asked.start_date, @asked.end_date]
    # Not by a comparison: the heading of the chart names it, and removes it.
    def settings_in_use? = chosen_dates.any? || converted?
    def chart_asked_for? = compared? || @asked.settings_sent?
    def settings_title = I18n.t("assets.show.chart_settings.#{convertible? ? 'with_currency' : 'title'}")
    def first_year = ((shared_sessions.first_date if comparison_asset) || priced_between.first).year

    def chart_heading = chart_name(:heading)

    # Names the chart by itself, for a visitor who hears the page.
    def chart_label = chart_name(:label)

    private

    def current? = !asset.retired? && fate_notice.nil? && asset.recently_priced?

    def newest_price = @newest_price ||= LiveQuotes::InstrumentPrice.build(asset: asset)

    def open_on(range)
      @range = ChartRange.new(range, returns: compared_returns || newest_price.returns_strip)
      return unless @range.start_date

      # On January 1, a coin's year counts from a close that isn't stored yet: its chart would be empty.
      @window = @window.starting([@range.start_date, asset.current_price_date].compact.min)
    end

    def compared_returns(**)
      shared_sessions.returns_strip(points: comparing_rates?, **) if returns_compared?
    end

    def shared_sessions = @shared_sessions ||= Comparisons::SharedSessions.new(compared_assets)

    def converted_returns
      Assets::ReturnsStripService.call(asset: asset, source_currency: asset.currency, target_currency: price_currency)
    end

    def priced_between
      @priced_between ||= asset.asset_values.pick("MIN(date)", "MAX(date)").compact
    end

    def chart_name(part)
      return I18n.t("instrument_prices.chart.#{own_unit || 'price'}.#{part}", symbol: asset.symbol) unless compared?

      I18n.t("instrument_prices.chart.#{comparing_rates? ? 'rates_compared' : 'compared'}",
             first: asset.symbol, second: comparison_asset.symbol)
    end

    # Converted into another currency, an index is an amount of money again.
    def own_unit = (OWN_UNITS[asset.category] if price_currency == asset.currency)

    def number_format
      return Charts::NumberFormat::CHANGE if compared? && !comparing_rates?
      return Charts::NumberFormat::PERCENT if asset.rate?
      return Charts::NumberFormat::PLAIN if own_unit

      Charts::NumberFormat.money(price_currency || "USD", decimals: price_decimals)
    end

    def price_decimals
      return 2..SmallNumber::DECIMALS unless asset.category == "foreign_exchange"

      digits = InstrumentPricesHelper::SMALL_UNIT_PRECISION.fetch(price_currency, InstrumentPricesHelper::PAIR_PRECISION)
      digits..digits
    end
  end
end
