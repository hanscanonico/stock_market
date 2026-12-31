# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::DeliveryService do
  let(:dates) { seed_sp500(Date.new(2026, 3, 2), 100, 95, 89, 92) }
  let(:deliveries) { ActionMailer::Base.deliveries }

  describe "a letter whose fall has come" do
    let!(:letter) { create(:letter, :confirmed, after_date: dates[1]) }

    it "sends it once, then deletes it", :aggregate_failures do
      2.times { described_class.call(letter.id, "arrival") }

      expect(deliveries.map(&:to)).to eq([[letter.email]])
      expect(Letter.exists?(letter.id)).to be(false)
      expect(LetterTally.find_by(event: "arrival").count).to eq(1)
    end

    it "keeps it for the next attempt if the mail server can't be reached", :aggregate_failures do
      mail_server_answers(Net::ReadTimeout.new)

      expect { described_class.call(letter.id, "arrival") }.to raise_error(described_class::MailServerUnavailable)
      expect(letter.reload).to be_present
      expect(LetterTally.count).to eq(0)
    end

    it "asks Resend to send it once, whatever the attempts" do
      described_class.call(letter.id, "arrival")

      expect(deliveries.sole.header["Resend-Idempotency-Key"].value).to eq("letter-arrival-#{letter.id}")
    end
  end

  it "doesn't send a letter whose fall came before it was confirmed", :aggregate_failures do
    letter = create(:letter, :confirmed, after_date: dates[2])

    described_class.call(letter.id, "arrival")

    expect(deliveries).to be_empty
    expect(letter.reload).to be_present
  end

  it "reminds a letter a year old once, and keeps it", :aggregate_failures do
    letter = create(:letter, :confirmed, confirmed_at: 13.months.ago)

    2.times { described_class.call(letter.id, "reminder") }

    expect(deliveries.size).to eq(1)
    expect(letter.reload.reminded_at).to be_within(1.second).of(Time.current)
  end

  it "asks to confirm only a letter that isn't", :aggregate_failures do
    unconfirmed = create(:letter)
    confirmed = create(:letter, :confirmed)

    [unconfirmed, confirmed].each { |letter| described_class.call(letter.id, "confirmation") }

    expect(deliveries.map(&:to)).to eq([[unconfirmed.email]])
  end

  it "refuses an email it doesn't know" do
    expect { described_class.call(1, "newsletter") }.to raise_error(ArgumentError)
  end

  it "sends nothing about a letter that is gone" do
    described_class.call(0, "arrival")

    expect(deliveries).to be_empty
  end
end
