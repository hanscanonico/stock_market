# frozen_string_literal: true

require "rails_helper"

RSpec.describe EmailDeliveryJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user, :pro) }
  let(:alert) { create(:indicator_alert, :gone_off, user: user) }

  before do
    alert
    ActionMailer::Base.deliveries.clear
  end

  def queue_email = IndicatorAlertMailer.triggered(user, [alert.id]).deliver_later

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

  it "knows a refusal for now by its answer, whatever the class", :aggregate_failures do
    later = Net::SMTP::Response.parse("454 4.7.0 Temporary authentication failure")
    never = Net::SMTP::Response.parse("535 5.7.8 Authentication failed")
    attempts = mail_server_answers(Net::SMTPAuthenticationError.new(later), Net::SMTPUnknownError.new(later),
                                   Net::WriteTimeout.new, Net::SMTPAuthenticationError.new(never), nil)

    expect(failure_of_sending).to be_a(Net::SMTPAuthenticationError)
    expect(attempts.size).to eq(4)
  end

  it "gives each email a key of its own" do
    attempts = mail_server_answers(nil)
    2.times { failure_of_sending }

    expect(keys(attempts).uniq.size).to eq(2)
  end

  it "keeps the key its sender gave, so that a second job for the same email gets it too" do
    attempts = mail_server_answers(nil)
    perform_enqueued_jobs do
      2.times { IndicatorAlertMailer.with(delivery_id: "same-email").triggered(user, [alert.id]).deliver_later }
    end

    expect(keys(attempts)).to eq(%w[same-email same-email])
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
