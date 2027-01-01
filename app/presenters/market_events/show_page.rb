# frozen_string_literal: true

module MarketEvents
  class ShowPage
    # What the alert button fills in: the settings of an indicator alert, or the price of a price alert. A price
    # alert is +passed+ when the price already stands at or beyond it: it would wait for the way back.
    Alert = Data.define(:settings, :price, :passed)

    attr_reader :asset, :event, :horizons

    delegate :cases, :rows, :first_date, :as_of, :enough?, :last_case, :sessions_since_last, :again, to: :answer

    def self.build(symbol:, event:)
      asset = Asset.find_by_symbol(symbol) || Asset.find_by_symbol(symbol.to_s.upcase)
      found = MarketEvent.find(event)
      raise ActiveRecord::RecordNotFound if asset.nil? || asset.rate? || found.nil?

      new(asset: asset, event: found)
    end

    def initialize(asset:, event:)
      @asset = asset
      @event = event
      @horizons = Horizons.for(asset)
    end

    def answered? = answer.present?
    def indexed? = indexed_events_of_asset.include?(event)
    def listed? = answered? && indexed?
    def name = asset.processed_name

    def share_picture
      (SharePictures::MarketEventPicture.new(asset: asset, event: event) if answered? && asset.current_price_date)
    end

    def newest_first = cases.reverse

    # The month ahead, which the opening sentence and the comparison with chance are about.
    def headline = rows.find { it.horizon == :month }

    def shown_rows = rows.select(&:enough?)

    # Whether any horizon has enough cases to hold against random groups of ordinary days.
    def compared? = rows.any?(&:chance)
    def columns = compared? ? %w[cases any chance] : %w[cases any]

    # A column for the median change after the cases, marked across with the one after any day.
    def chart
      Charts::Columns.new(shown_rows.to_h { |row| [row.sessions, [row.cases.change, row.any.change]] })
    end

    def still_priced? = !asset.retired? && asset.recently_priced?

    # Nil for a streak, which no alert can follow, and for an asset no alert can be set on.
    def alert
      return unless still_priced?
      return indicator_alert(Indicators::ReadyAlert.fetch(event.ready_alert)) if event.ready_alert

      case event.kind
      when :week then indicator_alert(weekly_move)
      when :day then price_alert(answer.last_close * (1 + (signed_size / 100.0)))
      when :year then price_alert(event.up ? answer.high : answer.low)
      end
    end

    def indexed_events = indexed_events_of_asset - [event]

    private

    def answer = @answer ||= AnswerService.call(asset: asset, event: event)
    def indexed_events_of_asset = MarketEvent::INDEXED.fetch(asset.symbol, [])

    def signed_size = event.up ? event.size : -event.size

    def indicator_alert(settings) = Alert.new(settings: settings, price: nil, passed: false)

    def price_alert(level)
      live = LiveQuotes::InstrumentPrice.build(asset: asset).price
      Alert.new(settings: nil, price: level, passed: live.present? && (event.up ? live >= level : live <= level))
    end

    # The alerts' rate of change over the sessions of a week.
    def weekly_move
      { indicator_kind: "roc", period: horizons.week, output: "value",
        comparator: event.up ? "crosses_above" : "crosses_below", threshold: signed_size }
    end
  end
end
