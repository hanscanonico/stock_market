# frozen_string_literal: true

module Billing
  # Stripe gives the card that pays a refused renewal to the customer, and charges the refused one again the next month:
  # it is still on the subscription. While the customer has a card, Stripe's page uses a new one once and forgets it.
  class UseNewCardService
    BOTH_CARDS = %w[default_payment_method customer.invoice_settings.default_payment_method].freeze

    def self.call(user)
      new(user).call
    end

    def initialize(user)
      @user = user
    end

    def call
      return unless @user.stripe_subscription_id

      subscription = Stripe::Subscription.retrieve({ id: @user.stripe_subscription_id, expand: BOTH_CARDS })
      customer = subscription.customer
      card = customer.invoice_settings.default_payment_method
      return unless card

      own_card = subscription.default_payment_method
      Stripe::Subscription.update(subscription.id, default_payment_method: card.id) if newer?(card, own_card)
      Stripe::Customer.update(customer.id, invoice_settings: { default_payment_method: "" })
    end

    private

    # A former subscriber who comes back may have left the customer a card older than the one they just gave.
    def newer?(card, own_card) = own_card.nil? || card.created > own_card.created
  end
end
