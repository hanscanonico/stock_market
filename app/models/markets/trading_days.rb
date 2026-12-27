# frozen_string_literal: true

module Markets
  # The sessions of New York whose closes we have, from the first one of the S&P 500 with 500 companies.
  class TradingDays
    FIRST = Extremes::IndexPage::SP500_FROM
    INDEX = "^GSPC"
    # Funds and futures arrive after the stocks each night, and a page without them would look finished.
    LAST_TO_ARRIVE = %w[AGG GC=F].freeze

    def last
      @last ||= [Assets::UsSession.new.date, *newest_dates(LAST_TO_ARRIVE)].compact.min
    end

    # The session of a day, or the last one before it: New York closes on weekends and holidays.
    def at(day) = sessions(..day).maximum(:date)
    def before(day) = sessions(...day).maximum(:date)
    def after(day) = sessions(day.next_day..).minimum(:date)

    private

    def sessions(dates) = Assets::Value.where(asset_id: index_id, date: dates).where(date: FIRST..(last || FIRST))

    # Not IN (subquery): with it, PostgreSQL reads thousands of sessions to find one.
    def index_id = @index_id ||= Asset.where(symbol: INDEX).pick(:id)

    def newest_dates(symbols) = Asset.where(symbol: symbols).pluck(:current_price_date)
  end
end
