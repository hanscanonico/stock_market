# frozen_string_literal: true

module SharePictures
  # A year of closes to the last one.
  class InstrumentPicture < Picture
    LINE_COLORS = { "positive" => Charts::OptionsBuilderService::EMERALD, "negative" => Charts::OptionsBuilderService::TERRACOTTA,
                    "unchanged" => Charts::OptionsBuilderService::INK_MUTED }.freeze

    attr_reader :asset

    def self.find(symbol:)
      asset = Asset.find_by(symbol: symbol.to_s)
      new(asset: asset) if asset&.current_price_date
    end

    def initialize(asset:)
      super()
      @asset = asset
    end

    def kind = "instrument"
    def subject = asset.symbol
    def route = :share_picture_instrument
    def path_params = { symbol: asset.symbol }
    def alt = I18n.t("share_pictures.instrument.alt", name: asset.processed_name)

    def card(view)
      closes = year_of_closes
      return if closes.size < 2

      first_day, first_close = closes.first
      last_day, last_close = closes.last
      change = figure_of(view, first_day, first_close, last_close)
      dates = I18n.t("share_pictures.instrument.dates", date: session(view, last_day))
      Card.new(title: asset.processed_name, dates: dates, figures: [change],
               chart: Card::Chart.new(lines: [Card::Line.new(points: closes, color: LINE_COLORS.fetch(change.tone))],
                                      baseline: first_close, log: false, from: session(view, first_day),
                                      to: session(view, last_day)))
    end

    private

    def stamps = [asset.current_price_date.strftime("%Y%m%d")]

    # From the last close a year before the newest, or from the first one.
    def year_of_closes
      last = asset.current_price_date
      start = asset.asset_values.where(date: ..last.years_ago(1)).maximum(:date)
      start ||= asset.asset_values.minimum(:date)
      asset.asset_values.where(date: start..last).order(:date).pluck(:date, :close).map do |day, close|
        [day, close.to_f]
      end
    end

    def figure_of(view, first_day, first_close, last_close)
      label = if first_day > asset.current_price_date.years_ago(1)
                I18n.t("share_pictures.instrument.since", date: session(view, first_day))
              else
                I18n.t("share_pictures.instrument.year")
              end
      return figure(view, label, ((last_close / first_close) - 1) * 100) unless asset.rate?

      points = last_close - first_close
      Card::Figure.new(label: label, value: view.signed_change(points, points: true),
                       tone: view.change_direction(points), color: nil)
    end
  end
end
