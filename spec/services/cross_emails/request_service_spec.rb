# frozen_string_literal: true

require "rails_helper"

RSpec.describe CrossEmails::RequestService do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(270) }

  def seed(closes) = seed_asset_values(index, sessions.first(closes.size)) { |_date, i| { open: closes[i], close: closes[i] } }
  def ask(email: "ann@example.com", symbol: "^GSPC", locale: "en") = described_class.call(email:, symbol:, locale:)
  def requested = CrossEmailTally.where(event: "requested").sum(:count)

  before do
    freeze_time
    seed(([100] * 210) + ([110] * 60))
  end

  context "with a new address" do
    it "waits for the cross opposite to the last one, after the last close known", :aggregate_failures do
      expect(ask(email: " Ann@Example.com ", locale: "fr")).to eq(:sent)

      expect(CrossEmail.sole).to have_attributes(email: "ann@example.com", asset: index, golden: false,
                                                 after_date: sessions.last, locale: "fr", confirmed_at: nil)
      expect(requested).to eq(1)
    end

    it "sends one email, which asks to confirm" do
      expect { ask }.to have_enqueued_mail(CrossEmailMailer, :confirmation).once
    end

    context "after a death cross" do
      before { seed_asset_values(index, (Date.new(2025, 1, 6)..).lazy.select(&:on_weekday?).first(60)) { { open: 50, close: 50 } } }

      it "waits for a golden cross" do
        ask

        expect(CrossEmail.sole.golden).to be(true)
      end
    end
  end

  context "with the address already waiting" do
    shared_examples "an address asked again" do
      it "answers the same and does nothing more", :aggregate_failures do
        expect { expect(ask(email: "  ANN@example.COM")).to eq(:sent) }.not_to have_enqueued_mail

        expect(CrossEmail.sole).to eq(waiting)
        expect(requested).to eq(0)
      end
    end

    context "unconfirmed" do
      let!(:waiting) { create(:cross_email, asset: index, email: "ann@example.com") }

      it_behaves_like "an address asked again"
    end

    context "confirmed" do
      let!(:waiting) { create(:cross_email, :confirmed, asset: index, email: "ann@example.com") }

      it_behaves_like "an address asked again"
    end

    it "waits for another index all the same" do
      create(:cross_email, asset: index, email: "ann@example.com")
      ndx = create(:index, symbol: "^NDX")
      seed_asset_values(ndx, sessions) { |_date, i| { open: i < 210 ? 100 : 110, close: i < 210 ? 100 : 110 } }

      expect { ask(symbol: "^NDX") }.to have_enqueued_mail(CrossEmailMailer, :confirmation).once
    end
  end

  describe "what it refuses" do
    it "takes no row and sends nothing for a wrong address", :aggregate_failures do
      expect { expect(ask(email: "ann at example")).to eq(:invalid) }.not_to have_enqueued_mail

      expect(CrossEmail.count).to eq(0)
    end

    it "takes only its three indexes", :aggregate_failures do
      create(:stock, symbol: "AAPL")

      expect { expect(ask(symbol: "AAPL")).to eq(:invalid) }.not_to have_enqueued_mail
      expect(ask(symbol: nil)).to eq(:invalid)
      expect(CrossEmail.count).to eq(0)
    end

    it "takes no index without a cross yet" do
      create(:index, symbol: "^FCHI")

      expect(ask(symbol: "^FCHI")).to eq(:invalid)
    end
  end

  context "with the day's confirmations all sent" do
    before { CrossEmailTally.create!(day: Date.current, event: "requested", count: CrossEmailTally::CONFIRMATIONS_PER_DAY) }

    it "asks to come back and keeps nothing", :aggregate_failures do
      expect { expect(ask).to eq(:busy) }.not_to have_enqueued_mail

      expect(CrossEmail.count).to eq(0)
      expect(requested).to eq(CrossEmailTally::CONFIRMATIONS_PER_DAY)
    end

    it "says the same to an address that waits already" do
      CrossEmail.create!(email: "ann@example.com", asset: index, golden: false, after_date: sessions.last, locale: "en")

      expect([ask, ask(email: "bob@example.com")]).to eq(%i[busy busy])
    end
  end

  context "with the day's emails at a cross all sent" do
    before { CrossEmailTally.create!(day: Date.current, event: "sent", count: CrossEmailTally::CROSSES_PER_DAY) }

    it "still sends the confirmation, from its own share" do
      expect { expect(ask).to eq(:sent) }.to have_enqueued_mail(CrossEmailMailer, :confirmation).once
    end
  end

  context "with one confirmation left today" do
    before { CrossEmailTally.create!(day: Date.current, event: "requested", count: CrossEmailTally::CONFIRMATIONS_PER_DAY - 1) }

    it "sends it" do
      expect { expect(ask).to eq(:sent) }.to have_enqueued_mail(CrossEmailMailer, :confirmation).once
    end
  end

  context "with one inbox spelled several ways" do
    before { %w[^NDX ^FCHI].each { |symbol| seed_asset_values(create(:index, symbol: symbol), sessions) { |_date, i| { open: i < 210 ? 100 : 110, close: i < 210 ? 100 : 110 } } } }

    it "sends it 3 confirmations at most, then answers the same and keeps nothing", :aggregate_failures do
      answers = [ask(email: "ann@gmail.com"), ask(email: "a.nn+1@gmail.com", symbol: "^NDX"),
                 ask(email: "ANN+x@googlemail.com", symbol: "^FCHI")]
      expect { expect(ask(email: "a.n.n@gmail.com")).to eq(:sent) }.not_to have_enqueued_mail

      expect(answers).to eq(%i[sent sent sent])
      expect(CrossEmail.count).to eq(3)
    end

    it "still remembers it once the unconfirmed addresses are gone, until the memory fades", :aggregate_failures do
      %w[^GSPC ^NDX ^FCHI].each { |symbol| ask(symbol: symbol) }
      CrossEmail.delete_all
      travel(CrossEmailMailbox::MEMORY - 1.minute)
      expect { ask }.not_to have_enqueued_mail

      travel(2.minutes)
      expect { ask }.to have_enqueued_mail(CrossEmailMailer, :confirmation).once
    end

    it "keeps a keyed hash of the mailbox, never the address" do
      ask(email: "a.nn+news@gmail.com")

      expect(CrossEmailMailbox.sole.digest).to eq(Mailbox.digest("ann@gmail.com")).and(satisfy { |digest| digest.exclude?("ann") })
    end
  end
end
