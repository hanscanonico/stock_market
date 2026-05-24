# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /subscription", type: :request do
  describe "#create" do
    context "when user has no stripe_customer_id" do
      let(:user) { create(:user) }

      before { sign_in user }

      it "creates a checkout session without calling Stripe::Subscription.list" do
        session_double = double(url: "https://checkout.stripe.com/pay/cs_test_123")
        expect(Stripe::Subscription).not_to receive(:list)
        expect(Stripe::Checkout::Session).to receive(:create).and_return(session_double)

        post subscription_path
        expect(response).to redirect_to("https://checkout.stripe.com/pay/cs_test_123")
      end
    end

    context "when user has an existing live subscription" do
      let(:user) { create(:user, :with_stripe) }

      before do
        sign_in user
        allow(Stripe::Subscription).to receive(:list).and_return(
          double(data: [double(status: "active")])
        )
      end

      it "redirects to account page with already_subscribed flash and does not call Checkout" do
        expect(Stripe::Checkout::Session).not_to receive(:create)

        post subscription_path
        expect(response).to redirect_to(edit_user_registration_path)
        follow_redirect!
        expect(response.body).to include(I18n.t("subscriptions.already_subscribed"))
      end
    end

    context "when user has a stripe_customer_id but no live subscriptions" do
      let(:user) { create(:user, :with_stripe) }

      before do
        sign_in user
        allow(Stripe::Subscription).to receive(:list).and_return(double(data: []))
      end

      it "creates a checkout session and redirects" do
        session_double = double(url: "https://checkout.stripe.com/pay/cs_test_456")
        expect(Stripe::Checkout::Session).to receive(:create).and_return(session_double)

        post subscription_path
        expect(response).to redirect_to("https://checkout.stripe.com/pay/cs_test_456")
      end
    end
  end
end
