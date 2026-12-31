# frozen_string_literal: true

module Arena
  # After the daily run: the letters of the Claude models on the monthly rounds they just finished, and those a
  # passing outage or a dead run left behind.
  class LettersJob < ApplicationJob
    queue_as :arena
    limits_concurrency key: "arena_letters", duration: 1.hour

    def perform
      take_back_stuck
      Letter.expired.find_each { it.update!(status: "failed") }
      rounds = Letter.due.includes(:agent).to_a
      RoundPurchases.of(rounds).each_value do |purchases|
        next if purchases.best.nil?

        LetterService.call(round: purchases.round, purchases: purchases)
      rescue LetterService::AccountUnavailableError => e
        return report(e, purchases.round)
      rescue StandardError => e
        report(e, purchases.round)
      end
    end

    private

    def take_back_stuck
      Letter.stuck.find_each do |letter|
        letter.update!(status: letter.billed? ? "failed" : "waiting", error_message: "left writing by a run that died")
        message = "Arena letter #{letter.id} of round #{letter.arena_round_id} was stuck writing"
        Rails.logger.error(message)
        Sentry.capture_message(message, extra: letter.slice(:requests, :input_tokens)) if Sentry.initialized?
      end
    end

    def report(error, round)
      Rails.logger.error("Arena::LettersJob round=#{round.id} failed: #{error.message}")
      Sentry.capture_exception(error, extra: { round_id: round.id }) if Sentry.initialized?
    end
  end
end
