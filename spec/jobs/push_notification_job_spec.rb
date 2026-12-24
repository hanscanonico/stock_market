# frozen_string_literal: true

require "rails_helper"

RSpec.describe PushNotificationJob do
  include ActiveJob::TestHelper

  let(:device) { create(:push_subscription) }
  let(:message) { { title: "KO: Rose to $70.00", body: "Dec 24", path: "/instruments/KO" } }

  def busy = WebPush::TooManyRequests.new(instance_double(Net::HTTPTooManyRequests, body: ""), "host")

  it "tries again while the push service can't take it", :aggregate_failures do
    [busy, Net::OpenTimeout.new, Errno::ECONNREFUSED.new, SocketError.new].each do |error|
      allow(WebPush).to receive(:payload_send).and_raise(error)

      expect { described_class.perform_now(device, message) }.to have_enqueued_job(described_class).with(device, message)
    end
  end

  it "has nothing to do for a device forgotten since" do
    allow(WebPush).to receive(:payload_send)
    described_class.perform_later(device, message)
    device.destroy!
    perform_enqueued_jobs

    expect(WebPush).not_to have_received(:payload_send)
  end
end
