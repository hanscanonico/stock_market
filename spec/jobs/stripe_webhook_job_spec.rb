# frozen_string_literal: true

require "rails_helper"

RSpec.describe StripeWebhookJob, type: :job do
  let(:handled_events) do
    %w[
      checkout.session.completed
      customer.subscription.updated
      customer.subscription.deleted
      invoice.payment_failed
    ]
  end

  handled_events = %w[
    checkout.session.completed
    customer.subscription.updated
    customer.subscription.deleted
    invoice.payment_failed
  ]

  handled_events.each do |event_type|
    it "calls Billing::SubscriptionHandlerService for #{event_type}" do
      event_json = JSON.generate({ id: "evt_test", type: event_type, data: { object: {} } })
      allow(Billing::SubscriptionHandlerService).to receive(:call)

      described_class.new.perform(event_json)

      expect(Billing::SubscriptionHandlerService).to have_received(:call)
    end
  end

  it "does not call handler for unhandled events" do
    event_json = JSON.generate({ id: "evt_test", type: "payment_intent.created", data: { object: {} } })
    allow(Billing::SubscriptionHandlerService).to receive(:call)

    described_class.new.perform(event_json)

    expect(Billing::SubscriptionHandlerService).not_to have_received(:call)
  end
end
