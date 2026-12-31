# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmails::SendService do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(330) }
  let(:golden_date) { sessions[210] }
  let(:death_date) { Articles::AverageCrossesService.call(symbol: "^GSPC").last_cross.date }

  def waiting(golden: false, after_date: sessions[269], **)
    create(:cross_email, :confirmed, asset: index, golden:, after_date:, **)
  end

  def sent = CrossEmailTally.where(event: "sent").sum(:count)
  def addressees = ActionMailer::Base.deliveries.flat_map(&:to)
  def refused(code) = Net::SMTP::Response.parse("#{code} <ann@example.com>: refused")

  before do
    travel_to(Time.zone.local(2026, 6, 15, 7))
    closes = ([100] * 210) + ([110] * 60) + ([50] * 60)
    seed_asset_values(index, sessions) { |_date, i| { open: closes[i], close: closes[i] } }
    ActionMailer::Base.deliveries.clear
  end

  it "has a golden then a death cross to send", :aggregate_failures do
    expect(Articles::AverageCrossesService.call(symbol: "^GSPC").crosses.map(&:golden)).to eq([true, false])
    expect(death_date).to be > sessions[270]
  end

  context "with the cross awaited after the last close known" do
    let!(:cross_email) { waiting(email: "ann@example.com", locale: "fr") }

    it "sends one email, in the language of the page, then deletes the address", :aggregate_failures do
      described_class.call

      expect(ActionMailer::Base.deliveries.sole).to have_attributes(to: ["ann@example.com"],
                                                                    subject: /\AS&P 500[[:space:]]: death cross\z/)
      expect(CrossEmail).not_to exist(cross_email.id)
      expect(sent).to eq(1)
    end

    it "sends nothing on the next run", :aggregate_failures do
      2.times { described_class.call }

      expect(ActionMailer::Base.deliveries.size).to eq(1)
      expect(sent).to eq(1)
    end
  end

  it "sends a golden cross to whoever awaits one" do
    waiting(golden: true, after_date: sessions[200], email: "bob@example.com")

    described_class.call

    expect(ActionMailer::Base.deliveries.sole.subject).to eq("S&P 500: golden cross")
  end

  describe "what it doesn't send" do
    it "sends nothing to an address not confirmed", :aggregate_failures do
      cross_email = waiting(confirmed_at: nil)

      described_class.call

      expect(ActionMailer::Base.deliveries).to be_empty
      expect(CrossEmail).to exist(cross_email.id)
    end

    it "sends nothing for a cross of the other kind", :aggregate_failures do
      cross_email = waiting(golden: true, after_date: golden_date)

      described_class.call

      expect(ActionMailer::Base.deliveries).to be_empty
      expect(CrossEmail).to exist(cross_email.id)
    end

    it "counts only a cross after the last close known", :aggregate_failures do
      on_the_day = waiting(after_date: death_date, email: "ann@example.com")
      after = waiting(after_date: death_date + 1, email: "bob@example.com")
      waiting(after_date: death_date - 1, email: "cy@example.com")

      described_class.call

      expect(addressees).to eq(["cy@example.com"])
      expect(CrossEmail.all).to contain_exactly(on_the_day, after)
    end

    it "sends nothing for an index without a cross" do
      waiting(asset: create(:index, symbol: "^NDX"))

      described_class.call

      expect(addressees).to be_empty
    end
  end

  context "with the day's confirmations all sent" do
    before { CrossEmailTally.create!(day: Date.current, event: "requested", count: CrossEmailTally::CONFIRMATIONS_PER_DAY) }

    it "still sends the emails at a cross, from their own share" do
      waiting(email: "ann@example.com")
      described_class.call

      expect(addressees).to eq(["ann@example.com"])
    end
  end

  context "with one email left today" do
    before { CrossEmailTally.create!(day: Date.current, event: "sent", count: CrossEmailTally::CROSSES_PER_DAY - 1) }

    it "sends the oldest confirmation first, and the other on a later day", :aggregate_failures do
      newer = waiting(email: "bob@example.com", confirmed_at: 1.day.ago)
      waiting(email: "ann@example.com", confirmed_at: 2.days.ago)

      described_class.call
      expect(addressees).to eq(["ann@example.com"])
      expect(CrossEmail.all).to eq([newer])

      described_class.call
      expect(addressees).to eq(["ann@example.com"])

      travel(1.day) { described_class.call }
      expect(addressees).to eq(["ann@example.com", "bob@example.com"])
      expect(CrossEmail.count).to eq(0)
    end
  end

  context "with an address the mail server refuses for good" do
    let!(:refused_row) { waiting(email: "ann@example.com", confirmed_at: 2.days.ago) }

    before do
      waiting(email: "bob@example.com", confirmed_at: 1.day.ago)
      allow(Rails.error).to receive(:report)
    end

    it "keeps that address, sends the next, and spends no share of the day on it", :aggregate_failures do
      mail_server_answers(Net::SMTPFatalError.new(refused("550")), nil)
      CrossEmailTally.create!(day: Date.current, event: "sent", count: CrossEmailTally::CROSSES_PER_DAY - 1)
      described_class.call

      expect(addressees).to eq(["bob@example.com"])
      expect(CrossEmail.all).to eq([refused_row])
      expect(refused_row.reload).to have_attributes(refusals: 1, first_refused_at: Time.current)
    end

    it "reports the first refusal alone, by its code, and deletes the address once refused 3 days in a row",
       :aggregate_failures do
      mail_server_answers(Net::SMTPFatalError.new(refused("550")), nil, Net::SMTPFatalError.new(refused("550")),
                          Net::SMTPFatalError.new(refused("550")), Net::SMTPFatalError.new(refused("550")))
      described_class.call
      travel(1.day) { described_class.call }
      travel(3.days - 1.minute) { described_class.call }
      expect(refused_row.reload.refusals).to eq(3)

      travel(3.days) { described_class.call }
      expect(CrossEmail.count).to eq(0)
      expect(Rails.error).to have_received(:report).once
                                                   .with(an_instance_of(Net::SMTPFatalError).and(having_attributes(message: "SMTP 550", cause: nil)),
                                                         context: { cross_email_id: refused_row.id })
    end
  end

  context "with a mail server that refuses for now" do
    let!(:cross_email) { waiting(email: "ann@example.com") }

    before { mail_server_answers(Net::SMTPServerBusy.new(refused("451"))) }

    it "fails without the address and keeps it for the next run", :aggregate_failures do
      expect { described_class.call }.to raise_error(Net::SMTPServerBusy) { |error|
        expect(error.message).not_to include("ann@example.com")
        expect(error.response.status).to eq("451")
      }

      expect(CrossEmail.all).to eq([cross_email])
      expect(sent).to eq(0)
    end
  end

  context "with a retry after an attempt whose answer was lost" do
    it "sends the same body again, under the same key", :aggregate_failures do
      waiting(email: "ann@example.com")
      attempts = mail_server_answers(Net::SMTPServerBusy.new(refused("451")), nil)
      expect { described_class.call }.to raise_error(Net::SMTPServerBusy)
      travel(1.hour) { described_class.call }

      first, second = attempts.map { |mail| [mail.html_part.body.decoded, mail.text_part.body.decoded, mail["Resend-Idempotency-Key"].value] }
      expect(second).to eq(first)
      expect(CrossEmail.count).to eq(0)
    end
  end
end
