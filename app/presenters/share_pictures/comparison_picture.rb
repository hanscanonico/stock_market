# frozen_string_literal: true

module SharePictures
  # Both lines of the page's chart, from the same close.
  class ComparisonPicture < Picture
    COLORS = [Charts::OptionsBuilderService::EMERALD, Charts::OptionsBuilderService::AZURE].freeze

    attr_reader :pair, :assets

    # Only the page's own address, so that a pair has one picture.
    def self.find(slug:)
      symbols = Comparisons::Pair.parse(slug)
      return unless symbols

      pair = Comparisons::Pair.for(*symbols)
      assets = pair.assets.index_by(&:symbol).values_at(*pair.symbols)
      self.for(pair: pair, assets: assets) if pair.slug == slug
    end

    def self.for(pair:, assets:) = (new(pair: pair, assets: assets) if assets.all? { it&.current_price_date })

    def initialize(pair:, assets:)
      super()
      @pair = pair
      @assets = assets
    end

    def kind = "comparison"
    def path_params = { pair: pair.slug }
    def listed? = pair.popular?

    def alt
      I18n.t("share_pictures.comparison.alt", first: assets.first.processed_name, second: assets.last.processed_name)
    end

    def card(view)
      lines = self.lines
      return unless lines

      from, to = [lines.first.points.first, lines.first.points.last].map { |day, _| session(view, day) }
      figures = assets.zip(lines).map do |asset, line|
        figure(view, asset.processed_name, line.points.last.last, color: line.color)
      end
      Card.new(title: I18n.t("compare.show.title", **pair.to_h), subtitle: I18n.t("share_pictures.comparison.subtitle"),
               dates: I18n.t("share_pictures.closes", from: from, to: to), figures: figures,
               chart: Card::Chart.new(lines: lines, baseline: 0, log: false, from: from, to: to))
    end

    private

    def lines
      data = Comparisons::FiguresService.call(assets: assets)&.chart_data
      days = data && data[:labels].map { |label| Date.iso8601(label) }
      return if days.nil? || days.size < 2

      data[:datasets].zip(COLORS).map { |set, color| Card::Line.new(points: days.zip(set[:data].map(&:to_f)), color: color) }
    end

    def stamps = assets.map { |asset| asset.current_price_date.strftime("%Y%m%d") }
  end
end
