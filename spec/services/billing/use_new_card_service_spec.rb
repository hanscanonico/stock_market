# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::UseNewCardService do
  let(:member) { build_stubbed(:user, stripe_subscription_id: "sub_123") }
  let(:on_customer) { { id: "pm_customer", created: 2 } }
  let(:on_subscription) { { id: "pm_subscription", created: 1 } }

  before do
    customer = { id: "cus_123", invoice_settings: { default_payment_method: on_customer } }
    subscription = Stripe::Subscription.construct_from(id: "sub_123", default_payment_method: on_subscription, customer: customer)
    allow(Stripe::Subscription).to receive(:retrieve).with({ id: "sub_123", expand: described_class::BOTH_CARDS }).and_return(subscription)
    allow(Stripe::Subscription).to receive(:update)
    allow(Stripe::Customer).to receive(:update)
    described_class.call(member)
  end

  it "moves the customer's card to the subscription", :aggregate_failures do
    expect(Stripe::Subscription).to have_received(:update).with("sub_123", default_payment_method: "pm_customer").ordered
    expect(Stripe::Customer).to have_received(:update).with("cus_123", invoice_settings: { default_payment_method: "" }).ordered
  end

  context "with a subscription that has no card" do
    let(:on_subscription) { nil }

    it "moves the customer's card to it" do
      expect(Stripe::Subscription).to have_received(:update).with("sub_123", default_payment_method: "pm_customer")
    end
  end

  context "with a newer card on the subscription" do
    let(:on_subscription) { { id: "pm_subscription", created: 3 } }

    it "keeps it, and takes the old one off the customer", :aggregate_failures do
      expect(Stripe::Subscription).not_to have_received(:update)
      expect(Stripe::Customer).to have_received(:update).with("cus_123", invoice_settings: { default_payment_method: "" })
    end
  end

  context "with no card on the customer" do
    let(:on_customer) { nil }

    it "changes nothing", :aggregate_failures do
      expect(Stripe::Subscription).not_to have_received(:update)
      expect(Stripe::Customer).not_to have_received(:update)
    end
  end

  context "with a subscription that has ended since" do
    let(:member) { build_stubbed(:user) }

    it "asks Stripe for nothing" do
      expect(Stripe::Subscription).not_to have_received(:retrieve)
    end
  end
end
