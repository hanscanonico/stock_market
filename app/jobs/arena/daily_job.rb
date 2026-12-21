# frozen_string_literal: true

module Arena
  # Runs after the asset price refresh (docs/adr/0003-arena-execution-settlement.md). Claude agents decide first,
  # outside any round lock (docs/adr/0005-claude-arena-decisions.md).
  class DailyJob < ApplicationJob
    queue_as :arena

    def perform
      today = Assets::Value.maximum(:date)
      return if today.nil?

      request_claude_decisions(today)
      Arena::Agent.active.find_each { |agent| advance(agent, today) }
      rank_settled_cohorts
      TradeEmailsJob.perform_later
    end

    private

    def request_claude_decisions(today)
      due = Arena::Agent.active.where(strategy_key: Arena::StrategyRegistry.claude_keys)
                        .select { |agent| agent.trades_on?(today) }
      due.each_with_index do |agent, i|
        Arena::ClaudeDecisionService.call(agent: agent, as_of: today)
      rescue Arena::ClaudeDecisionService::AccountUnavailableError => e
        return report_account_unavailable(e, due.drop(i), today)
      rescue StandardError => e
        report(e, agent, today)
      end
    end

    def report_account_unavailable(error, held, today)
      slugs = held.map(&:slug)
      Rails.logger.error("Arena::DailyJob Anthropic account unavailable, #{slugs.size} Claude agents hold: " \
                         "#{error.message}")
      return unless Sentry.initialized?

      Sentry.capture_exception(error, fingerprint: ["arena-anthropic-account-unavailable"],
                                      extra: { date: today.to_s, held_agent_slugs: slugs })
    end

    def advance(agent, today)
      round = agent.current_round
      case Arena::Calendar.step(agent.horizon, round&.started_on, today)
      when :open then open_round(agent, today)
      when :roll
        RoundSettlementService.call(round: round, settle_on: today)
        open_round(agent, today)
      when :rebalance
        RebalanceService.call(round: round, on: today)
        SnapshotService.call(round: round, on: today)
      when :mark then SnapshotService.call(round: round, on: today)
      end
    rescue StandardError => e
      report(e, agent, today)
    end

    def report(error, agent, today)
      Rails.logger.error("Arena::DailyJob agent=#{agent.id} (#{agent.slug}) failed: #{error.message}")
      return unless Sentry.initialized?

      Sentry.capture_exception(error, extra: { agent_id: agent.id, agent_slug: agent.slug, horizon: agent.horizon,
                                               date: today.to_s })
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
