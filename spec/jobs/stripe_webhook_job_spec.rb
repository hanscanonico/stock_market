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

  describe "retry policy" do
    let(:event_json) do
      JSON.generate({ id: "evt_test", type: "customer.subscription.updated", data: { object: {} } })
    end

    around do |example|
      previous_adapter = ActiveJob::Base.queue_adapter
      ActiveJob::Base.queue_adapter = :test
      example.run
    ensure
      ActiveJob::Base.queue_adapter = previous_adapter
    end

    described_class::RETRYABLE_INFRASTRUCTURE_ERRORS.each do |error_class|
      it "retries #{error_class} instead of dropping the event" do
        allow(Billing::SubscriptionHandlerService).to receive(:call).and_raise(error_class)

        expect { described_class.perform_now(event_json) }.not_to raise_error
        expect(described_class).to have_been_enqueued
      end
    end

    it "does not retry a validation error" do
      allow(Billing::SubscriptionHandlerService).to receive(:call).and_raise(ActiveRecord::RecordInvalid)

      expect { described_class.perform_now(event_json) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(described_class).not_to have_been_enqueued
    end

    it "does not retry an arbitrary SQL error" do
      allow(Billing::SubscriptionHandlerService).to receive(:call).and_raise(ActiveRecord::StatementInvalid)

      expect { described_class.perform_now(event_json) }.to raise_error(ActiveRecord::StatementInvalid)
      expect(described_class).not_to have_been_enqueued
    end

    it "gives up after the configured number of attempts" do
      allow(Billing::SubscriptionHandlerService).to receive(:call).and_raise(ActiveRecord::ConnectionFailed)

      job = described_class.new(event_json)
      retry_key = described_class::RETRYABLE_INFRASTRUCTURE_ERRORS.to_s
      job.exception_executions = { retry_key => described_class::MAX_ATTEMPTS - 1 }

      expect { job.perform_now }.to raise_error(ActiveRecord::ConnectionFailed)
      expect(described_class).not_to have_been_enqueued
    end
  end
end
