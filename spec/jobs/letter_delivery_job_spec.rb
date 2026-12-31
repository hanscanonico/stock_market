# frozen_string_literal: true

require "rails_helper"

RSpec.describe LetterDeliveryJob do
  let(:letter) { create(:letter) }

  it "reports a mail account's refusal with its code only, never the address it quotes" do
    error = Net::SMTPAuthenticationError.new(Net::SMTP::Response.parse("535 5.7.8 <#{letter.email}> refused"))
    mail_server_answers(error)

    expect { described_class.perform_now(letter.id, "confirmation") }
      .to raise_error(Net::SMTPAuthenticationError) { |raised| expect([raised.message, raised.cause]).to eq(["SMTP 535", nil]) }
  end

  it "tries again while the mail server can't be reached" do
    mail_server_answers(Net::ReadTimeout.new)

    expect { described_class.perform_now(letter.id, "confirmation") }.to have_enqueued_job(described_class)
  end
end
