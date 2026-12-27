# frozen_string_literal: true

class SubscriptionsController < ApplicationController
  # Broader than User::GRACE_STATUSES: blocks a second checkout even for
  # unpaid/incomplete subs, not just the grace-period statuses that preserve Pro access.
  LIVE_STATUSES = %w[active trialing past_due unpaid incomplete].freeze

  before_action :authenticate_user!, unless: :open_to_visitors?

  def new
    return redirect_to root_path, alert: t("subscriptions.already_pro") if current_user&.pro?

    track_paywall_view
    @page = Subscriptions::PricingPage.build
  end

  def create
    return ask_to_sign_up unless user_signed_in?

    if existing_live_subscription?
      return redirect_to edit_user_registration_path,
                         alert: t("subscriptions.already_subscribed")
    end

    session = Stripe::Checkout::Session.create(
      mode: "subscription",
      client_reference_id: current_user.id.to_s,
      line_items: [{ price: Rails.application.credentials.stripe&.dig(:price_id_monthly), quantity: 1 }],
      discounts: [{ coupon: ProPrice::COUPON }],
      success_url: success_subscription_url,
      cancel_url: cancel_subscription_url,
      **checkout_customer
    )
    Funnel::TrackService.call(user: current_user, event: :checkout_started)
    redirect_to session.url, allow_other_host: true
  rescue Stripe::StripeError => e
    report_stripe_error(e)
    redirect_back_or_to(new_subscription_path, alert: t("subscriptions.checkout_failed"))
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
    report_stripe_error(e)
    redirect_to edit_user_registration_path, alert: t("subscriptions.portal_failed")
  end

  private

  # An email sends its member here to be offered the free trial, which needs them signed in.
  def open_to_visitors? = action_name.in?(%w[new create]) && params[:member] != "true"

  def ask_to_sign_up
    store_location_for(:user, new_subscription_path)
    redirect_to new_user_registration_path, notice: t("gates.subscription_signup")
  end

  # Backstop for a link not built with paywall_link_to: a hover alone must not count as a view.
  def track_paywall_view
    return if !user_signed_in? || request.headers["X-Sec-Purpose"] == "prefetch"

    Funnel::TrackService.call(user: current_user, event: :paywall_viewed)
  end

  # Stripe rejects customer and customer_email together.
  def checkout_customer
    if current_user.stripe_customer_id.present?
      { customer: current_user.stripe_customer_id }
    else
      { customer_email: current_user.email }
    end
  end

  def report_stripe_error(error)
    Rails.logger.error("[Stripe] #{action_name}: #{error.class}: #{error.message}")
    Sentry.capture_exception(error, extra: { user_id: current_user.id })
  end

  def existing_live_subscription?
    return false if current_user.stripe_customer_id.blank?

    Stripe::Subscription.list(
      customer: current_user.stripe_customer_id,
      status: "all",
      limit: 10
    ).data.any? { |s| LIVE_STATUSES.include?(s.status) }
  end
end
