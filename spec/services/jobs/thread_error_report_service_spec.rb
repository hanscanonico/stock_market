# frozen_string_literal: true

require "rails_helper"

RSpec.describe Jobs::ThreadErrorReportService do
  include ActiveSupport::Testing::TimeHelpers

  let(:outage) { ActiveRecord::ConnectionNotEstablished.new("queue database unreachable") }

  before do
    described_class::REPORTED_AT.clear
    allow(Sentry).to receive(:capture_exception)
  end

  it "sends the error to Sentry" do
    described_class.call(outage)

    expect(Sentry).to have_received(:capture_exception).with(outage)
  end

  context "with the same kind of error again within the quiet period" do
    it "sends only the first" do
      described_class.call(outage)
      travel(described_class::QUIET_PERIOD - 1.second) do
        described_class.call(ActiveRecord::ConnectionNotEstablished.new("still unreachable"))
      end

      expect(Sentry).to have_received(:capture_exception).once
    end
  end

  context "with the same kind of error after the quiet period" do
    it "sends both" do
      described_class.call(outage)
      travel(described_class::QUIET_PERIOD + 1.second) do
        described_class.call(ActiveRecord::ConnectionNotEstablished.new("unreachable again"))
      end

      expect(Sentry).to have_received(:capture_exception).twice
    end
  end

  context "with another kind of error within the quiet period" do
    it "sends both" do
      described_class.call(outage)
      described_class.call(ActiveRecord::StatementTimeout.new("maintenance timed out"))

      expect(Sentry).to have_received(:capture_exception).twice
    end
  end

  context "with a job error Sentry's job integration already sent" do
    let(:job_error) { ArgumentError.new("job failed").tap { |e| e.instance_variable_set(Sentry::CAPTURED_SIGNATURE, true) } }

    it "neither sends it again nor holds back the next error of its kind" do
      allow(Sentry).to receive(:initialized?).and_return(true)
      described_class.call(job_error)
      described_class.call(ArgumentError.new("thread failed"))

      expect(Sentry).to have_received(:capture_exception).once
      expect(Sentry).not_to have_received(:capture_exception).with(job_error)
    end
  end
end
