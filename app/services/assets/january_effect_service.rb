# frozen_string_literal: true

module Assets
  # An index of small companies against one of large companies, in each January and in each month of the calendar.
  class JanuaryEffectService
    include Callable
    include ArticleDataQueries
    include FinishedMonths

    # Changes in percent. The gaps are taken from rounded figures, so that a reader who subtracts finds the same.
    Month = Data.define(:first_day, :small, :large) do
      def gap = (small.round(1) - large.round(1)).round(1)
    end
    Average = Data.define(:total, :ahead, :small, :large) do
      def gap = (small - large).round(2)
      def ahead_share = ahead * 100.0 / total
    end
    # +running+ is the January under way, +last_month+ the first day of the last finished month.
    Result = Data.define(:last_date, :last_month, :januaries, :running, :averages)

    def initialize(small:, large:)
      @symbols = [small, large]
    end

    def call
      assets = find_assets(@symbols)
      cached("january_effect", assets, @symbols) { compute(assets) } if assets.size == 2
    end

    private

    def compute(assets)
      @bars = assets.map { |asset| closes_since_last_hole(asset).to_h }
      @closes = @bars.map { |bars| month_ends(bars.to_a) }
      months = finished_months
      by_month = months.group_by { |month| month.first_day.month }
      return if by_month[1].nil?

      Result.new(last_date: last_date, last_month: months.last.first_day, januaries: by_month[1], running: running,
                 averages: by_month.sort.to_h.transform_values { |months| average(months) })
    end

    def finished_months
      @closes.map(&:keys).reduce(:&).filter_map { |first_day| month(first_day, @closes.pluck(first_day)) }
    end

    def last_date = @last_date ||= @bars.map { |bars| bars.keys.last }.min

    def running
      first_day = last_date.beginning_of_month
      month(first_day, @bars.pluck(last_date)) if first_day.month == 1
    end

    def month(first_day, closes)
      before = @closes.pluck(first_day << 1)
      return unless [*before, *closes].all?

      small, large = before.zip(closes).map { |from, to| ((to / from) - 1) * 100 }
      Month.new(first_day: first_day, small: small, large: large)
    end

    def average(months)
      Average.new(total: months.size, ahead: months.count { |month| month.gap.positive? },
                  small: mean(months.map(&:small)), large: mean(months.map(&:large)))
    end

    def mean(changes) = (changes.sum / changes.size).round(2)
  end
end
