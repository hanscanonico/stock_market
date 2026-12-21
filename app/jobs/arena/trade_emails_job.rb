# frozen_string_literal: true

module Arena
  # One email per user covering every agent that traded since the last run. Each agent's stamp moves whether or not
  # its owner gets the email, so upgrading or switching emails on never sends old trades.
  class TradeEmailsJob < ApplicationJob
    queue_as :notifications

    def perform
      User.where(id: Agent.active.select(:user_id)).find_each { |user| email(user) }
    end

    private

    def email(user)
      trade_ids = user.arena_agents.active.flat_map do |agent|
        new_trades = claim_new_trades(agent)
        agent.email_trades? && Entitlement.email_arena_trades?(user) ? new_trades : []
      end
      TradeMailer.new_trades(user, trade_ids).deliver_later if trade_ids.any?
    rescue StandardError => e
      Rails.logger.error("Arena::TradeEmailsJob: user #{user.id} failed: #{e.message}")
      Sentry.capture_exception(e, extra: { user_id: user.id }) if Sentry.initialized?
    end

    def claim_new_trades(agent)
      agent.with_lock do
        trades = Trade.where(arena_round_id: agent.rounds.select(:id))
        trades = trades.where("arena_trades.created_at > ?", agent.trades_emailed_at) if agent.trades_emailed_at
        ids, stamps = trades.order(:id).pluck(:id, :created_at).transpose
        # Skips validations: an old config the registry no longer accepts must not repeat its emails.
        agent.update_columns(trades_emailed_at: stamps.max) if ids
        ids.to_a
      end
    end
  end
end
