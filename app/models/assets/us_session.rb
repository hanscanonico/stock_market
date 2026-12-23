# frozen_string_literal: true

module Assets
  # The US stocks we follow, at the newest session most of them share.
  class UsSession
    # Below a dollar, one tick is a double-digit move.
    MIN_PRICE = 1

    # A sync in progress keeps the last complete lists: it moves the stocks to the new session one by one.
    def self.last_sync_finished_at
      AssetSyncRun.status_completed.where(category: ["stock", nil]).maximum(:finished_at)
    end

    # A run older than STALE_AFTER lost its jobs and will never finish.
    def self.syncing?
      AssetSyncRun.status_running.exists?(category: ["stock", nil], created_at: AssetSyncRun::STALE_AFTER.ago..)
    end

    # The date most stocks share, because a few are always ahead or behind.
    def date
      @date ||= us_stocks.where.not(current_price_date: nil).group(:current_price_date).count
                         .max_by { |date, count| [count, date] }&.first
    end

    # Most closes arrive hours after the first ones. When a month's last weekday is a holiday, the next session ends it.
    def last_finished_month
      return unless date

      next_month = date.next_month.beginning_of_month
      date >= next_month.prev_weekday ? date.beginning_of_month : date.prev_month.beginning_of_month
    end

    # The exchange opens on every year's last weekday.
    def last_finished_year
      last_finished_month&.then { |month| month.next_month.year - 1 }
    end

    def stocks
      us_stocks.where(current_price_date: date).where(current_price: MIN_PRICE..)
    end

    # { condition => [[stock, value]] } for the stocks each condition holds for, in one pass over their bars.
    def matches(conditions)
      candidates = stocks.to_a
      answers = Indicators::ConditionEvaluationService.answers(conditions.product(candidates))
      conditions.index_with do |condition|
        candidates.filter_map do |stock|
          answer = answers.fetch([condition, stock])
          [stock, answer.value] if answer.holds?
        end
      end
    end

    def us_stocks
      Asset.by_type(:stock).where(currency: "USD")
    end
  end
end
