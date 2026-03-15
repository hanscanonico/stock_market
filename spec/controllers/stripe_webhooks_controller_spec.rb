# frozen_string_literal: true

require "rails_helper"

RSpec.describe StripeWebhooksController, type: :controller do
  describe "POST #create" do
    let(:payload) { '{"id":"evt_test","type":"checkout.session.completed","data":{"object":{}}}' }
    let(:secret) { "whsec_test" }

    context "with valid signature" do
      before do
        event = Stripe::Event.construct_from(JSON.parse(payload, symbolize_names: true))
        allow(Stripe::Webhook).to receive(:construct_event).and_return(event)
        allow(StripeWebhookJob).to receive(:perform_later)
      end

      it "returns 200" do
        post :create, body: payload
        expect(response).to have_http_status(:ok)
      end

      it "enqueues StripeWebhookJob" do
        post :create, body: payload
        expect(StripeWebhookJob).to have_received(:perform_later)
      end
    end

    context "with invalid signature" do
      before do
        allow(Stripe::Webhook).to receive(:construct_event)
          .and_raise(Stripe::SignatureVerificationError.new("bad sig", "header"))
      end

      it "returns 400" do
        post :create, body: payload
        expect(response).to have_http_status(:bad_request)
      end
    end
  end
end
