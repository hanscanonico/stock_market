# frozen_string_literal: true

module Comparisons
  class ShowPage
    ANSWERED = %w[1Y 10Y].freeze

    attr_reader :pair, :assets, :figures

    delegate :popular?, to: :pair
    delegate :end_date, :sides, :windows, :year_range_gaps, :chart_data, to: :figures

    def self.build(symbols:)
      by_symbol = Pair.assets.where(symbol: symbols).index_by(&:symbol)
      raise ActiveRecord::RecordNotFound unless by_symbol.size == 2

      pair = Pair.for(*symbols)
      new(pair: pair, assets: pair.symbols.map { |symbol| by_symbol.fetch(symbol) })
    end

    def initialize(pair:, assets:)
      @pair = pair
      @assets = assets
      @figures = FiguresService.call(assets: assets) or raise ActiveRecord::RecordNotFound
    end

    def price_list = @price_list ||= LiveQuotes::PriceList.new(assets, compared: true)
    def heading_values = pair.to_h
    def title = I18n.t("compare.show.title", **heading_values)

    def share_picture
      (SharePictures::ComparisonPicture.new(pair: pair, assets: assets) if assets.all?(&:current_price_date))
    end

    def seo_values
      { **heading_values, first_name: assets.first.processed_name, second_name: assets.last.processed_name }
    end

    def answered_windows
      windows.select { |window| ANSWERED.include?(window.label) }.take_while { |window| window.changes.all? }
    end

    def other_popular_pairs = Pair.popular_with(*pair.symbols) - [pair]

    def chart_options = Charts::OptionsBuilderService.call(number_format: Charts::NumberFormat::CHANGE)

    def chart_start = Date.parse(chart_data[:labels].first)

    # Each note is [i18n key, values]; every one is shown only where its reason holds on this pair.
    def notes
      [
        ([:ends, { date: session(end_date) }] if sides.map(&:last_date).uniq.size > 1),
        ([:stale, { date: session(end_date) }] if figures.stale),
        ([:starts, { symbol: later_start.asset.symbol, date: session(later_start.first_date) }] if gap?(:start)),
        ([:after_end, { date: session(end_date) }] if gap?(:end)),
        *break_notes,
        *year_range_notes
      ].compact
    end

    private

    def later_start = figures.later_start
    def session(date) = I18n.l(date, format: :session)

    def gap?(reason) = figures.gaps.include?(reason)

    def break_notes
      figures.gaps.grep(Range).map { |days| [:break, { from: session(days.begin), to: session(days.end) }] }
    end

    def year_range_notes
      year_range_gaps.map { |side| [:year_range_short, { symbol: side.asset.symbol, date: session(end_date) }] }
    end
  end
end
