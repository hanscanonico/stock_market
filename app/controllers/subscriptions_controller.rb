# frozen_string_literal: true

class SubscriptionsController < ApplicationController
  before_action :authenticate_user!

  def new
    redirect_to root_path, alert: t("subscriptions.already_pro") if current_user.pro?
  end

  def create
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
end
