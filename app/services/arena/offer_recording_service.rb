# frozen_string_literal: true

module Arena
  # Keeps what each succeeded house decision was offered as Offer rows (docs/adr/0055-arena-offers.md), for every
  # decision still without them: a run that failed is made up by the next.
  class OfferRecordingService
    include Callable

    def call
      Decision.status_succeeded.joins(:agent).where(arena_agents: { user_id: nil }).where.missing(:offers)
              .find_each { |decision| record_reporting(decision) }
    end

    private

    def record_reporting(decision)
      record(decision)
    rescue StandardError => e
      Rails.logger.error("Arena::OfferRecordingService decision #{decision.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { arena_decision_id: decision.id }) if Sentry.initialized?
    end

    def record(decision)
      candidates = Array(decision.input_payload["candidates"]).select { |candidate| candidate["holding"].nil? }
      assets = Asset.where(symbol: candidates.pluck("symbol")).pluck(:symbol, :id).to_h
      chosen = decision.picks.first(decision.input_payload.dig("portfolio", "top_n").to_i).pluck("symbol")
      rows = candidates.filter_map do |candidate|
        next unless (asset_id = assets[candidate["symbol"]])

        { arena_decision_id: decision.id, asset_id: asset_id, analysts: analysts(candidate["flagged_by"]),
          chosen: chosen.include?(candidate["symbol"]) }
      end
      Offer.insert_all(rows, unique_by: %i[arena_decision_id asset_id]) if rows.any?
    end

    # The payload names the analysts by label.
    def analysts(labels) = Array(labels).filter_map { |label| analyst_keys[label]&.to_s }

    def analyst_keys
      @analyst_keys ||= ShortlistService::HOUSE_ANALYSTS.index_by { |key| StrategyRegistry.fetch(key).label }
    end
  end
end
