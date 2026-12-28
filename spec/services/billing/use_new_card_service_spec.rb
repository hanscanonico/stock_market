# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::UseNewCardService do
  let(:member) { build_stubbed(:user, :with_stripe) }
  let(:card) { "pm_new" }

  before do
    customer = Stripe::Customer.construct_from(id: member.stripe_customer_id, invoice_settings: { default_payment_method: card })
    allow(Stripe::Customer).to receive(:retrieve).with(member.stripe_customer_id).and_return(customer)
    allow(Stripe::Customer).to receive(:update)
    allow(Stripe::Subscription).to receive(:update)
    described_class.call(member)
  end

  it "moves the customer's card to the subscription", :aggregate_failures do
    expect(Stripe::Subscription).to have_received(:update)
      .with(member.stripe_subscription_id, default_payment_method: "pm_new").ordered
    expect(Stripe::Customer).to have_received(:update)
      .with(member.stripe_customer_id, invoice_settings: { default_payment_method: "" }).ordered
  end

  context "with no card on the customer" do
    let(:card) { nil }

    it "leaves the subscription its own", :aggregate_failures do
      expect(Stripe::Subscription).not_to have_received(:update)
      expect(Stripe::Customer).not_to have_received(:update)
    end
  end

  context "with a subscription that has ended since" do
    let(:member) { build_stubbed(:user, stripe_customer_id: "cus_123") }

    it "asks Stripe for nothing" do
      expect(Stripe::Customer).not_to have_received(:retrieve)
    end
  end
end
