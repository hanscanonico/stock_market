# frozen_string_literal: true

module Assets
  class OvernightReturnsService
    include Callable
    include ArticleDataQueries

    # What 1 becomes over each part, dividends included when the asset pays some.
    Growth = Data.define(:night, :session) do
      def whole = night * session
      def night_ahead? = night > session
    end
    # +months+ gives what 1 had become by the last session of each, from the first close on.
    Result = Data.define(:first_date, :last_date, :days, :total, :years, :months, :rising_nights, :rising_sessions)

    def initialize(symbol:, from: nil)
      @symbol = symbol
      @from = from
    end

    def call
      asset = find_assets([@symbol]).first
      cached("overnight_returns", [asset], @symbol, @from) { compute(asset) } if asset
    end

    private

    def compute(asset)
      closes = closes_since_last_hole(asset, from: @from)
      return if closes.size < 2

      opens = asset.asset_values.where(date: closes.first.first..).where("high > low").pluck(:date, :open).to_h
      days = split(closes, opens)
      Result.new(first_date: closes.first.first, last_date: closes.last.first,
                 days: days.size, total: compound(days.values),
                 years: grown_in_each_year(days),
                 months: [[closes.first.first, compound([])], *grown_by_month(days)],
                 rising_nights: share(days.values, &:night), rising_sessions: share(days.values, &:session))
    end

    # A day without an open counts whole as a session: an official year end, or a bar filled from its close (ADR 0009).
    def split(closes, opens)
      closes.each_cons(2).to_h do |(_, before), (date, close)|
        open = opens.fetch(date, before).to_f
        [date, Growth.new(night: open / before, session: close / open)]
      end
    end

    def grown_in_each_year(days)
      days.group_by { |date, _| date.year }.transform_values { |year| compound(year.map(&:last)) }
    end

    def grown_by_month(days)
      grown = compound([])
      days.group_by { |date, _| date.beginning_of_month }.values.map do |month|
        grown = compound([grown, *month.map(&:last)])
        [month.last.first, grown]
      end
    end

    def compound(days) = Growth.new(night: days.map(&:night).inject(1, :*), session: days.map(&:session).inject(1, :*))
    def share(days, &) = days.map(&).count { |growth| growth > 1 }.fdiv(days.size) * 100
  end
end
