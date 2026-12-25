# frozen_string_literal: true

module LiveQuotes
  # The YearChart of each asset of a list, read together.
  class YearCharts
    WEEK = "DATE_TRUNC('week', date)"

    def initialize(assets, today: Date.current)
      @asset_ids = assets.map(&:id)
      @start = Assets::GroupReturnsService::PERIODS.fetch(:year).call(today)
    end

    # Nil without a year of closes.
    def of(live)
      first_close = first_closes[live.asset.id]
      return unless first_close&.positive? && live.asset.current_price_date&.after?(@start)

      YearChart.new(live: live, start: @start, first_close: first_close) do
        weekly_closes.fetch(live.asset.id, []).map { |_, date, close| [date, close] }
      end
    end

    private

    def first_closes
      @first_closes ||= Assets::Value.closes_at(@start, asset_ids: @asset_ids,
                                                        max_age: Assets::GroupReturnsService::MAX_START_AGE)
    end

    # A list has no room for more.
    def weekly_closes
      @weekly_closes ||= Assets::Value.where(asset_id: @asset_ids, date: @start.next_day..)
                                      .order(:asset_id, Arel.sql(WEEK), date: :desc)
                                      .pluck(Arel.sql("DISTINCT ON (asset_id, #{WEEK}) asset_id"), :date, :close)
                                      .group_by(&:first)
    end
  end
end
