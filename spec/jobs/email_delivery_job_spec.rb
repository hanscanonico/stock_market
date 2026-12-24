# frozen_string_literal: true

require "rails_helper"

RSpec.describe EmailDeliveryJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user, :pro) }
  let(:alert) { create(:indicator_alert, user: user) }

  before do
    skip_sentry_job_wrapper(described_class)
    alert
    ActionMailer::Base.deliveries.clear
  end

  def queue_email = IndicatorAlertMailer.triggered(user, [alert]).deliver_later

  def failure_of_sending
    perform_enqueued_jobs { queue_email }
    nil
  rescue Minitest::UnexpectedError => e
    e.error
  end

  def keys(attempts) = attempts.map { |mail| mail["Resend-Idempotency-Key"].value }

  it "sends an email again until the server takes it, under one key", :aggregate_failures do
    attempts = mail_server_answers(Net::SMTPServerBusy.new("451 try later"), Net::ReadTimeout.new, Errno::ECONNREFUSED.new, nil)

    expect(failure_of_sending).to be_nil
    expect(ActionMailer::Base.deliveries.map(&:to)).to eq([[user.email]])
    expect(attempts.size).to eq(4)
    expect(keys(attempts).uniq.sole).to be_present
  end

  it "gives each email a key of its own" do
    attempts = mail_server_answers(nil)
    2.times { failure_of_sending }

    expect(keys(attempts).uniq.size).to eq(2)
  end

  it "gives up after eight attempts, over more than an hour", :aggregate_failures do
    attempts = mail_server_answers(Net::SMTPServerBusy.new("451 try later"))
    waits = []
    ActiveSupport::Notifications.subscribed(->(event) { waits << event.payload[:wait] }, "enqueue_retry.active_job") do
      expect(failure_of_sending).to be_a(Net::SMTPServerBusy)
    end

    expect(attempts.size).to eq(8)
    expect(waits.sum).to be > 1.hour
  end

  it "doesn't insist on an email refused for good", :aggregate_failures do
    attempts = mail_server_answers(Net::SMTPFatalError.new("550 no such user"))

    expect(failure_of_sending).to be_a(Net::SMTPFatalError)
    expect(attempts.size).to eq(1)
  end

  it "drops the email of an account deleted since", :aggregate_failures do
    attempts = mail_server_answers(nil)
    queue_email
    user.destroy!

    expect { perform_enqueued_jobs }.not_to raise_error
    expect(attempts).to be_empty
  end
end
