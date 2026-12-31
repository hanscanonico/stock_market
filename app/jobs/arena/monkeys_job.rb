# frozen_string_literal: true

module Arena
  # After the daily run, and once after the deploy that brought the monkeys (docs/adr/0046-arena-monkeys.md).
  class MonkeysJob < ApplicationJob
    queue_as :arena
    limits_concurrency key: "arena_monkeys", duration: 1.hour

    def perform
      due = MonkeysService.due
      return if due.empty?

      currencies = UniverseService.assets.select(:currency).distinct.map(&:currency_or_usd).uniq
      fx_rates = Replay::FxRates.new(currencies, ends_on: Date.current)
      due.each do |horizon, started_on, ends_on|
        MonkeysService.call(horizon: horizon, started_on: started_on, ends_on: ends_on, fx_rates: fx_rates)
      rescue StandardError => e
        report(e, horizon, started_on, ends_on)
      end
    end

    private

    def report(error, *rounds)
      Rails.logger.error("Arena::MonkeysJob #{rounds.join(' ')} failed: #{error.message}")
      Sentry.capture_exception(error, extra: { rounds: rounds.map(&:to_s) }) if Sentry.initialized?
    end
  end
end
