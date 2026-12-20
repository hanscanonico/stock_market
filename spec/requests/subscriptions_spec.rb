# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Subscriptions" do
  describe "GET /subscription/new" do
    before do
      create_list(:stock, 2)
      create(:crypto)
      sign_in create(:user)
    end

    it "states how many instruments and indicators the app really has" do
      get new_subscription_path

      expect(response.body).to include("Full price history on 3 instruments")
      expect(response.body).to include("48 technical chart indicators")
    end

    it "states them in French on the French page" do
      get new_subscription_path(locale: "fr")

      expect(response.body).to include("Historique complet des prix sur 3 instruments")
      expect(response.body).to include("48 indicateurs techniques")
    end
  end

  describe "POST /subscription" do
    describe "#create" do
      context "when user has no stripe_customer_id" do
        let(:user) { create(:user) }

        before { sign_in user }

        it "creates a checkout session without calling Stripe::Subscription.list" do
          session_double = double(url: "https://checkout.stripe.com/pay/cs_test_123")
          expect(Stripe::Subscription).not_to receive(:list)
          allow(Stripe::Checkout::Session).to receive(:create).and_return(session_double)

          post subscription_path
          expect(response).to redirect_to("https://checkout.stripe.com/pay/cs_test_123")
          expect(Stripe::Checkout::Session).to have_received(:create)
        end

        it "pre-fills the checkout with the account email" do
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path

          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_including(customer_email: user.email))
          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_excluding(:customer))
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
          allow(Stripe::Checkout::Session).to receive(:create).and_return(session_double)

          post subscription_path
          expect(response).to redirect_to("https://checkout.stripe.com/pay/cs_test_456")
          expect(Stripe::Checkout::Session).to have_received(:create)
        end

        it "reuses the Stripe customer instead of sending the email" do
          allow(Stripe::Checkout::Session).to receive(:create).and_return(double(url: "https://checkout.stripe.com/x"))

          post subscription_path

          expect(Stripe::Checkout::Session).to have_received(:create)
            .with(hash_including(customer: user.stripe_customer_id))
          expect(Stripe::Checkout::Session).to have_received(:create).with(hash_excluding(:customer_email))
        end
      end

      context "when Stripe fails" do
        let(:user) { create(:user) }
        let(:error) { Stripe::InvalidRequestError.new("No such price: 'price_123'", "price") }

        before do
          sign_in user
          allow(Stripe::Checkout::Session).to receive(:create).and_raise(error)
          allow(Sentry).to receive(:capture_exception)
        end

        it "shows a generic message instead of Stripe's" do
          post subscription_path
          expect(flash[:alert]).to eq(I18n.t("subscriptions.checkout_failed"))
        end

        it "reports the error to Sentry" do
          post subscription_path

          expect(Sentry).to have_received(:capture_exception).with(error, extra: { user_id: user.id })
        end
      end
    end

    describe "#portal" do
      let(:user) { create(:user, :with_stripe) }
      let(:error) { Stripe::InvalidRequestError.new("No such customer: 'cus_123'", "customer") }

      before do
        sign_in user
        allow(Stripe::BillingPortal::Session).to receive(:create).and_raise(error)
        allow(Sentry).to receive(:capture_exception)
      end

      context "when Stripe fails" do
        it "redirects to the account page with a generic message" do
          post portal_subscription_path
          expect(response).to redirect_to(edit_user_registration_path)
          expect(flash[:alert]).to eq(I18n.t("subscriptions.portal_failed"))
        end

        it "reports the error to Sentry" do
          post portal_subscription_path

          expect(Sentry).to have_received(:capture_exception).with(error, extra: { user_id: user.id })
        end
      end
    end
  end
end
