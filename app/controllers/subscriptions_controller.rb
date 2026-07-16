# frozen_string_literal: true

class SubscriptionsController < ApplicationController
  # Broader than User::GRACE_STATUSES: blocks a second checkout even for
  # unpaid/incomplete subs, not just the grace-period statuses that preserve Pro access.
  LIVE_STATUSES = %w[active trialing past_due unpaid incomplete].freeze

  before_action :authenticate_user!

  def new
    return redirect_to root_path, alert: t("subscriptions.already_pro") if current_user.pro?

    @free_alert_limit = IndicatorAlert::FREE_ALERT_LIMIT
    @free_screener_limit = Ability::FREE_SCREENER_DAILY_LIMIT
    @free_saved_screener_limit = SavedScreener::FREE_LIMIT
    @pro_saved_screener_limit = SavedScreener::PRO_LIMIT
  end

  def create
    if existing_live_subscription?
      return redirect_to edit_user_registration_path,
                         alert: t("subscriptions.already_subscribed")
    end

    session = Stripe::Checkout::Session.create(
      mode: "subscription",
      customer: current_user.stripe_customer_id.presence,
      client_reference_id: current_user.id.to_s,
      line_items: [{ price: Rails.application.credentials.stripe&.dig(:price_id_monthly), quantity: 1 }],
      success_url: success_subscription_url,
      cancel_url: cancel_subscription_url
    )
    redirect_to session.url, allow_other_host: true
  rescue Stripe::StripeError => e
    redirect_back fallback_location: new_subscription_path, alert: e.message
  end

  def success
    @pending = current_user.free?
  end

  def cancel; end

  def portal
    session = Stripe::BillingPortal::Session.create(
      customer: current_user.stripe_customer_id,
      return_url: edit_user_registration_url
    )
    redirect_to session.url, allow_other_host: true
  rescue Stripe::StripeError => e
    Rails.logger.error("[StripePortal] #{e.class}: #{e.message}")
    redirect_to edit_user_registration_path, alert: e.message
  end

  private

  def existing_live_subscription?
    return false if current_user.stripe_customer_id.blank?

    Stripe::Subscription.list(
      customer: current_user.stripe_customer_id,
      status: "all",
      limit: 10
    ).data.any? { |s| LIVE_STATUSES.include?(s.status) }
  end
end
