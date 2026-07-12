# frozen_string_literal: true

module Arena
  # Daily orchestrator (runs after the asset price refresh). For each active
  # agent: open a round if it has none, settle + reopen when its window has
  # ended, otherwise rebalance-if-due and snapshot. Then rank settled cohorts.
  class DailyJob < ApplicationJob
    queue_as :critical

    def perform
      today = Assets::Value.maximum(:date)
      return if today.nil?

      Arena::Agent.active.find_each { |agent| advance(agent, today) }
      rank_settled_cohorts
    end

    private

    def advance(agent, today)
      round = agent.current_round
      return open_round(agent, today) if round.nil?

      if Arena::Calendar.period_ended?(agent.horizon, round.started_on, today)
        RoundSettlementService.call(round: round, settle_on: today)
        open_round(agent, today)
      else
        if Arena::Calendar.rebalance_due?(agent.horizon, round.started_on, today)
          RebalanceService.call(round: round, on: today)
        end
        SnapshotService.call(round: round, on: today)
      end
    rescue StandardError => e
      Rails.logger.error("Arena::DailyJob agent=#{agent.id} (#{agent.slug}) failed: #{e.message}")
      if Sentry.initialized?
        Sentry.capture_exception(e, extra: { agent_id: agent.id, agent_slug: agent.slug, horizon: agent.horizon,
                                             date: today.to_s })
      end
    end

    def open_round(agent, today)
      Arena::RoundOpeningService.call(agent: agent, on: today)
    end

    def rank_settled_cohorts
      Arena::Round.where(status: "settled", rank: nil)
                  .distinct.pluck(:horizon, :started_on)
                  .each { |horizon, started_on| Arena::Round.rank_cohort!(horizon: horizon, started_on: started_on) }
    end
  end
end
