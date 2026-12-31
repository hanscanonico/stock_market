# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::DeliveryService do
  include ActiveSupport::Testing::TimeHelpers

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

    [Net::OpenTimeout.new, Errno::EHOSTUNREACH.new, Errno::ECONNREFUSED.new, SocketError.new("no such host"),
     OpenSSL::SSL::SSLError.new("handshake")].each do |error|
      it "forgets the attempt after #{error.class}, which leaves nothing on its way" do
        mail_server_answers(error)

        expect { described_class.call(letter.id, "arrival") }.to raise_error(described_class::MailServerUnavailable)
        expect(letter.reload.attempted_at).to be_nil
      end
    end

    it "forgets an attempt the server turned away" do
      mail_server_answers(Net::SMTPServerBusy.new(Net::SMTP::Response.parse("421 busy")))

      expect { described_class.call(letter.id, "arrival") }.to raise_error(described_class::MailServerUnavailable)
      expect(letter.reload.attempted_at).to be_nil
    end

    it "keeps an attempt whose answer may have come too late" do
      mail_server_answers(Net::ReadTimeout.new)

      expect { described_class.call(letter.id, "arrival") }.to raise_error(described_class::MailServerUnavailable)
      expect(letter.reload.attempted_at).to be_within(1.second).of(Time.current)
    end

    context "with an earlier attempt that may have gone" do
      let(:first_attempt) { Time.current.floor }

      before do
        letter.update!(attempted_at: first_attempt)
        travel_to first_attempt + 1.hour
      end

      it "keeps the attempt, even if the next one can't connect", :aggregate_failures do
        mail_server_answers(Errno::ECONNREFUSED.new)

        expect { described_class.call(letter.id, "arrival") }.to raise_error(described_class::MailServerUnavailable)
        expect(letter.reload.attempted_at).to eq(first_attempt)
      end

      it "keeps the attempt, even if the next one is refused for good" do
        mail_server_answers(Net::SMTPFatalError.new(Net::SMTP::Response.parse("550 unknown")))
        described_class.call(letter.id, "arrival")

        expect(letter.reload).to have_attributes(refusals: 1, attempted_at: first_attempt)
      end
    end

    context "with an attempt older than Resend remembers its key" do
      before { letter.update!(attempted_at: (described_class::KEY_LIFE + 1.minute).ago) }

      it "holds it, sent no more, rather than risk a second email or delete it, and says so", :aggregate_failures do
        allow(Rails.error).to receive(:report)

        2.times { described_class.call(letter.id, "arrival") }

        expect(deliveries).to be_empty
        expect(letter.reload.held_at).to be_within(1.second).of(Time.current)
        expect(Letter.due(10, Letters::Fall.new(10).entered_on)).to be_empty
        expect(Rails.error).to have_received(:report).once.with(kind_of(described_class::OutcomeUnknown), context: { letter_id: letter.id })
      end

      it "sends it again once the owner clears the hold" do
        described_class.call(letter.id, "arrival")
        letter.reload.update!(held_at: nil, attempted_at: nil)

        described_class.call(letter.id, "arrival")

        expect(deliveries.size).to eq(1)
      end
    end

    context "with an attempt within the key's life" do
      before { letter.update!(attempted_at: (described_class::KEY_LIFE - 1.minute).ago) }

      it "sends it under the same key" do
        described_class.call(letter.id, "arrival")

        expect(deliveries.sole.header["Resend-Idempotency-Key"].value).to eq("letter-arrival-#{letter.id}")
      end
    end
  end

  describe "an address the mail server refuses for good" do
    let(:refusal) { Net::SMTPFatalError.new(Net::SMTP::Response.parse("550 5.1.1 <someone@example.com> unknown")) }

    before { allow(Rails.error).to receive(:report) }

    %w[arrival reminder].each do |kind|
      it "counts each #{kind} refused, reports the first only, then deletes the letter after three days",
         :aggregate_failures do
        letter = create(:letter, :confirmed, after_date: dates[1], confirmed_at: 13.months.ago)
        mail_server_answers(refusal)

        2.times { described_class.call(letter.id, kind) }
        expect(letter.reload).to have_attributes(refusals: 2, first_refused_at: be_within(1.second).of(Time.current))
        expect(Rails.error).to have_received(:report).once.with(
          having_attributes(message: "SMTP 550"), context: { letter_id: letter.id }
        )

        travel described_class::REFUSED_DAYS - 1.minute
        described_class.call(letter.id, kind)
        expect(letter.reload.refusals).to eq(3)
        travel 2.minutes
        described_class.call(letter.id, kind)
        expect(Letter.exists?(letter.id)).to be(false)
        expect(LetterTally.count).to eq(0)
      end
    end

    it "starts the count again once a reminder goes" do
      letter = create(:letter, :confirmed, confirmed_at: 13.months.ago, refusals: 2, first_refused_at: 1.day.ago)

      described_class.call(letter.id, "reminder")

      expect(letter.reload).to have_attributes(refusals: 0, first_refused_at: nil, attempted_at: nil)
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
