# frozen_string_literal: true

module Arena
  # Once, after the deploy that made settlement save what each holding was worth: docs/adr/0054-what-decided-a-round.md.
  class SettledValuesJob < ApplicationJob
    queue_as :maintenance

    def perform
      SettledValuesService.due.find_each do |round|
        SettledValuesService.call(round: round)
      rescue StandardError => e
        Rails.logger.error("Arena::SettledValuesJob round=#{round.id} failed: #{e.message}")
        Sentry.capture_exception(e, extra: { round_id: round.id }) if Sentry.initialized?
      end
    end
  end
end
