# frozen_string_literal: true

require "rails_helper"

RSpec.describe LetterDeliveryJob do
  let(:letter) { create(:letter) }

  def answer(code, text) = Net::SMTPFatalError.new(Net::SMTP::Response.parse("#{code} #{text}"))

  it "reports a refusal with its code only, never the address it quotes" do
    mail_server_answers(answer(550, "5.1.1 <#{letter.email}> unknown"))

    expect { described_class.perform_now(letter.id, "confirmation") }
      .to raise_error(Letters::DeliveryService::MailServerRefused) { |error|
        expect([error.message, error.cause]).to eq(["Net::SMTPFatalError 550", nil])
      }
  end

  it "tries again while the mail server can't be reached" do
    mail_server_answers(Net::ReadTimeout.new)

    expect { described_class.perform_now(letter.id, "confirmation") }.to have_enqueued_job(described_class)
  end
end
