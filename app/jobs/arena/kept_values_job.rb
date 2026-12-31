# frozen_string_literal: true

module Arena
  # After each daily run, and once after the deploy that shipped it: docs/adr/0061-first-purchases-kept.md.
  class KeptValuesJob < ApplicationJob
    queue_as :maintenance

    def perform
      KeptValueService.due.find_each do |round|
        KeptValueService.call(round: round)
      rescue StandardError => e
        Rails.logger.error("Arena::KeptValuesJob round=#{round.id} failed: #{e.message}")
        Sentry.capture_exception(e, extra: { round_id: round.id }) if Sentry.initialized?
      end
    end
  end
end
