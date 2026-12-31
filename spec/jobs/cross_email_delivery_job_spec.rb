# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmailDeliveryJob do
  include ActiveJob::TestHelper

  let(:cross_email) { create(:cross_email, email: "ann@example.com") }

  def refused(code) = Net::SMTP::Response.parse("#{code} 5.1.1 <ann@example.com>: Recipient address rejected")

  def failure_of_sending
    perform_enqueued_jobs { CrossEmailMailer.confirmation(cross_email).deliver_later }
    nil
  rescue Minitest::UnexpectedError => e
    e.error
  end

  it "sends the emails of the mailer" do
    expect(CrossEmailMailer.delivery_job).to eq(described_class)
  end

  it "keeps the address out of a refusal for good", :aggregate_failures do
    attempts = mail_server_answers(Net::SMTPFatalError.new(refused("550")))
    error = failure_of_sending

    expect(error).to be_a(Net::SMTPFatalError)
    expect(error.message).not_to include("ann@example.com")
    expect(error.response.status).to eq("550")
    expect(attempts.size).to eq(1)
  end

  it "tries a refusal for now again, then fails without the address", :aggregate_failures do
    attempts = mail_server_answers(Net::SMTPServerBusy.new(refused("451")))
    error = failure_of_sending

    expect(error).to be_a(Net::SMTPServerBusy)
    expect(error.message).not_to include("ann@example.com")
    expect(attempts.size).to eq(EmailDeliveryJob::MAX_ATTEMPTS)
  end

  it "sends the email once the server takes it" do
    mail_server_answers(Net::SMTPServerBusy.new(refused("451")), nil)
    ActionMailer::Base.deliveries.clear

    expect([failure_of_sending, ActionMailer::Base.deliveries.flat_map(&:to)]).to eq([nil, ["ann@example.com"]])
  end
end
