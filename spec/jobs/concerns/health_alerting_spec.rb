# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthAlerting do
  let(:job_class) do
    stub_const("Monitoring::ProbeJob", Class.new(ApplicationJob) do
      include HealthAlerting

      def perform(message, extra = {})
        alert(message, extra: extra)
      end
    end)
  end

  before do
    allow(Rails.logger).to receive(:error)
    allow(Sentry).to receive(:capture_message)
  end

  context "with Sentry initialized" do
    before { allow(Sentry).to receive(:initialized?).and_return(true) }

    it "logs and sends a Sentry message prefixed with the job's class name" do
      job_class.new.perform("3 lanes stalled", { lane: "imports" })

      expect(Rails.logger).to have_received(:error).with('Monitoring::ProbeJob: 3 lanes stalled {"lane":"imports"}')
      expect(Sentry).to have_received(:capture_message)
        .with("Monitoring::ProbeJob: 3 lanes stalled", level: :error, extra: { lane: "imports" })
    end

    context "without extra context" do
      it "sends the Sentry message without an extra payload" do
        job_class.new.perform("3 lanes stalled")

        expect(Rails.logger).to have_received(:error).with("Monitoring::ProbeJob: 3 lanes stalled")
        expect(Sentry).to have_received(:capture_message).with("Monitoring::ProbeJob: 3 lanes stalled", level: :error)
      end
    end
  end

  context "without Sentry initialized" do
    before { allow(Sentry).to receive(:initialized?).and_return(false) }

    it "only logs" do
      job_class.new.perform("3 lanes stalled")

      expect(Rails.logger).to have_received(:error).with("Monitoring::ProbeJob: 3 lanes stalled")
      expect(Sentry).not_to have_received(:capture_message)
    end
  end
end
