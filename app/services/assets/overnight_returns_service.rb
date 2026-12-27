# frozen_string_literal: true

module Assets
  # Splits each day into the night, from the last close to the open, and the session, from the open to the close.
  class OvernightReturnsService
    include Callable
    include ArticleDataQueries

    # What 1 becomes over each part, dividends included when the asset pays some.
    Growth = Data.define(:night, :session) do
      def whole = night * session
      def night_ahead? = night > session
    end
    Result = Data.define(:first_date, :last_date, :days, :total, :years, :rising_nights, :rising_sessions)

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

      opens = asset.asset_values.where(date: closes.first.first..).where.not(open: 0).pluck(:date, :open).to_h
      days = split(closes, opens)
      Result.new(first_date: closes.first.first, last_date: closes.last.first,
                 days: days.size, total: compound(days.values),
                 years: days.group_by { |date, _| date.year }.transform_values { |year| compound(year.map(&:last)) },
                 rising_nights: share(days.values, &:night), rising_sessions: share(days.values, &:session))
    end

    # A day without an open, such as a year end taken from the official list, counts whole as a session.
    def split(closes, opens)
      closes.each_cons(2).to_h do |(_, before), (date, close)|
        open = opens.fetch(date, before).to_f
        [date, Growth.new(night: open / before, session: close / open)]
      end
    end

    def compound(days) = Growth.new(night: days.map(&:night).inject(:*), session: days.map(&:session).inject(:*))
    def share(days, &) = days.map(&).count { |growth| growth > 1 }.fdiv(days.size) * 100
  end
end
