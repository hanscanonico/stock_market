# frozen_string_literal: true

module Billing
  # Stripe gives the card that pays a refused renewal to the customer, then charges the refused one again, still on the
  # subscription. Its page keeps a new card only while the customer has none, hence the last line.
  class UseNewCardService
    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      return unless @user.stripe_subscription_id

      card = Stripe::Customer.retrieve(@user.stripe_customer_id).invoice_settings.default_payment_method
      return unless card

      Stripe::Subscription.update(@user.stripe_subscription_id, default_payment_method: card)
      Stripe::Customer.update(@user.stripe_customer_id, invoice_settings: { default_payment_method: "" })
    end
  end
end
