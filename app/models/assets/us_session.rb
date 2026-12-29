# frozen_string_literal: true

module Assets
  # The US stocks we follow, at the newest session most of them share.
  class UsSession
    include SessionMonths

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

    def stocks
      us_stocks.where(current_price_date: date).where(current_price: MIN_PRICE..)
    end

    # { condition => [[stock, value]] } for the stocks each condition holds for.
    def matches(conditions)
      answers(conditions).transform_values do |found|
        found.filter_map { |stock, answer, _| [stock, answer.value] if answer.holds? }
      end
    end

    # { condition => [[stock, answer, distance]] } for every stock, in one pass over their bars.
    def answers(conditions, among: stocks.to_a)
      answers = Indicators::ConditionEvaluationService.answers_with_distances(conditions.product(among))
      conditions.index_with { |condition| among.map { |stock| [stock, *answers.fetch([condition, stock])] } }
    end

    def us_stocks
      Asset.by_type(:stock).where(currency: "USD")
    end
  end
end
