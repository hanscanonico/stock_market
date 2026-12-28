# frozen_string_literal: true

class PlanMailer < ApplicationMailer
  after_deliver :mark_as_told, if: -> { @told }

  helper :alerts, :application, :indicator_alerts, :instrument_prices, :live_quotes, :price_alerts

  # Nothing if Pro is back since, or if nothing is paused any more.
  def pro_ended(user)
    @kept_alerts = Entitlement.active_alert_limit(user)
    @kept_agents = Entitlement.arena_agent_limit(user)
    @alerts = user.alerts_by_kind.flat_map { it.paused_by_plan.includes(:asset).to_a }.sort_by(&:created_at)
    @agents = user.arena_agents.paused.order(:created_at, :id).to_a
    mail(to: user.email, subject: default_i18n_subject(paused: paused)) if @kept_alerts && (@alerts + @agents).any?
  end

  # Nothing if the payment went through since.
  def payment_refused(user)
    mail(to: user.email) if user.payment_refused?
  end

  # Nothing if it was canceled since, or if an earlier try has left.
  def renewal_notice(user, renews_at, cents, currency)
    return if !user.may_be_charged? || user.told_of_renewal?(renews_at)

    @told = user
    @renews_at = renews_at.in_time_zone(t(".time_zone"))
    @amount = cents.fdiv(100)
    @currency = currency
    mail(to: user.email, subject: default_i18n_subject(date: l(@renews_at.to_date, format: :long)))
  end

  private

  # Without validation: the email has left, and an account that failed it would get another each day.
  def mark_as_told
    @told.renewal_notice_sent_at = Time.current
    @told.save!(validate: false)
  end

  def paused
    { alerts: @alerts, agents: @agents }.reject { |_, list| list.empty? }
                                        .map { |kind, list| t(".#{kind}.paused", count: list.size) }
                                        .to_sentence
  end
end
