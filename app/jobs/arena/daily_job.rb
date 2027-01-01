# frozen_string_literal: true

module Arena
  # Runs once every price of the day is in (docs/adr/0012-nightly-sync-schedule.md). Claude agents decide first,
  # outside any round lock (docs/adr/0005-claude-arena-decisions.md).
  class DailyJob < ApplicationJob
    queue_as :arena
    limits_concurrency key: "arena_daily", duration: 1.hour # the health check's rerun waits for a slow run

    def perform
      today = UniverseService.newest_price_date
      return if today.nil?

      request_claude_decisions(today)
      record_offers
      Arena::Agent.active.find_each { |agent| advance(agent, today) }
      rank_settled_cohorts
      KeptValuesJob.perform_later
      WinnersAndLosersJob.perform_later
      MonkeysJob.perform_later
      LettersJob.perform_later
      Contests::LineupJob.perform_later
      TradeEmailsJob.perform_later
    end

    private

    def request_claude_decisions(today)
      due = claude_agents_due(today)
      due.each_with_index do |agent, i|
        Arena::ClaudeDecisionService.call(agent: agent, as_of: today)
      rescue Arena::ClaudeDecisionService::AccountUnavailableError => e
        return report_account_unavailable(e, due.drop(i), today)
      rescue StandardError => e
        report(e, agent, today)
      end
    end

    # A failure here leaves the decisions alone: the next run records what this one couldn't.
    def record_offers
      OfferRecordingService.call
    rescue StandardError => e
      Rails.logger.error("Arena::DailyJob offers failed: #{e.message}")
      Sentry.capture_exception(e) if Sentry.initialized?
    end

    # Coins are under a fifth of their shortlist, and between two rounds nothing else trades on a weekend.
    def claude_agents_due(today)
      agents = Arena::Agent.active.where(strategy_key: Arena::StrategyRegistry.claude_keys)
      return agents.select { |agent| agent.trades_on?(today) } if UniverseService.shares_priced_on?(today)

      agents.select { |agent| agent.opens_round_on?(today) }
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
      round = agent.reload.current_round # its owner may have paused it since the run began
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
                  .distinct.pluck(:horizon, :ends_on)
                  .each { |horizon, ends_on| Arena::Round.rank_cohort!(horizon: horizon, ends_on: ends_on) }
    end
  end
end
