# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::SubscriptionHandlerService do
  def build_event(type, object_attrs)
    Stripe::Event.construct_from(
      id: "evt_test",
      type: type,
      data: { object: object_attrs }
    )
  end

  describe "checkout.session.completed" do
    let(:user) { create(:user) }

    it "sets stripe fields and upgrades plan" do
      event = build_event("checkout.session.completed", {
        client_reference_id: user.id.to_s,
        customer: "cus_123",
        subscription: "sub_123"
      })

      described_class.call(event)

      user.reload
      expect(user.stripe_customer_id).to eq("cus_123")
      expect(user.stripe_subscription_id).to eq("sub_123")
      expect(user.subscription_status).to eq("active")
      expect(user.plan).to eq("pro")
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("checkout.session.completed", {
          client_reference_id: "99999",
          customer: "cus_123",
          subscription: "sub_123"
        })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "customer.subscription.updated" do
    let(:user) { create(:user, :with_stripe) }

    it "updates subscription_status and keeps plan as pro for grace statuses" do
      event = build_event("customer.subscription.updated", {
        id: user.stripe_subscription_id,
        status: "past_due"
      })

      described_class.call(event)

      user.reload
      expect(user.subscription_status).to eq("past_due")
      expect(user.plan).to eq("pro")
    end

    it "is idempotent for unchanged status" do
      event = build_event("customer.subscription.updated", {
        id: user.stripe_subscription_id,
        status: "active"
      })

      expect(user).not_to receive(:sync_plan_from_stripe!)
      described_class.call(event)
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("customer.subscription.updated", { id: "sub_unknown", status: "active" })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "customer.subscription.deleted" do
    let(:user) { create(:user, :with_stripe) }

    it "calls cancel_stripe_data!" do
      event = build_event("customer.subscription.deleted", { id: user.stripe_subscription_id })

      described_class.call(event)

      user.reload
      expect(user.stripe_subscription_id).to be_nil
      expect(user.subscription_status).to eq("canceled")
      expect(user.plan).to eq("free")
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("customer.subscription.deleted", { id: "sub_unknown" })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end

  describe "invoice.payment_failed" do
    let(:user) { create(:user, :with_stripe) }

    it "sets subscription_status to past_due and keeps plan as pro" do
      event = build_event("invoice.payment_failed", { customer: user.stripe_customer_id })

      described_class.call(event)

      user.reload
      expect(user.subscription_status).to eq("past_due")
      expect(user.plan).to eq("pro")
    end

    context "with missing user" do
      it "does nothing" do
        event = build_event("invoice.payment_failed", { customer: "cus_unknown" })
        expect { described_class.call(event) }.not_to raise_error
      end
    end
  end
end
