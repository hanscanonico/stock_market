# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlertMailer do
  let(:locale) { "en" }
  let(:user) { create(:user, :pro, email: "trader@example.com", locale: locale) }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:fired_on) { Date.new(2026, 12, 22) }
  let(:alerts) { [price_alert(apple)] }
  let(:mail) { described_class.triggered(user, alerts) }
  let(:html) { Nokogiri::HTML(mail.html_part.decoded).text.squish }
  let(:text) { mail.text_part.decoded }

  def price_alert(asset, **)
    create(:indicator_alert, user: user, asset: asset, indicator_kind: "sma", period: 3, output: "value",
                             comparator: "is_below", threshold: 2000.5, last_triggered_bar_on: fired_on, **)
  end

  # The day after the alert went off closes far higher.
  before do
    [1100, 1200, 1234.5, 9000].each.with_index(-2) do |close, day|
      create(:stock_value, asset: apple, date: fired_on + day, open: close, high: close, low: close, close: close)
    end
  end

  it "says in its subject which asset did what", :aggregate_failures do
    expect(mail.to).to eq(["trader@example.com"])
    expect(mail.subject).to eq("AAPL: SMA (3) is below 2,000.5")
  end

  it "gives the close and the values of the day that set it off, with a link", :aggregate_failures do
    [html, text.squish].each do |body|
      expect(body).to include("One of your alerts went off:", "Apple Inc. (AAPL)", "SMA (3) is below 2,000.5",
                              "On Dec 22, 2026: Price (close) at 1,234.5, SMA (3) at 1,178.17")
      expect(body).not_to include("9,000")
      expect(body).not_to include("paused")
    end
    expect(mail.html_part.decoded).to include('/instruments/AAPL"')
    expect(text).to include("/instruments/AAPL\n")
  end

  it "leads to all the alerts, for a reader who may have to sign in" do
    expect([mail.html_part.decoded, text]).to all(include("/indicator_alerts?member=true"))
  end

  context "with an alert that went off during the session" do
    let(:price) { { asset_id: apple.id, price: 1240.5, at: Time.utc(2026, 12, 22, 17, 4).in_time_zone("America/New_York") } }
    let(:mail) { described_class.triggered(user, alerts, [price]) }

    it "gives the price, its time and the value it made, and says that the day goes on", :aggregate_failures do
      [html, text.squish].each do |body|
        expect(body).to include("At $1,240.50 (Dec 22, 2026, 12:04 PM in New York): SMA (3) at 1,180.17", "The day wasn't over yet.")
        expect(body).not_to include("On Dec 22, 2026")
      end
    end

    context "with an indicator that reads the day's high" do
      let(:price) { super().merge(low: 1200.0, high: 1260.0) }
      let(:alerts) do
        [create(:indicator_alert, user: user, asset: apple, indicator_kind: "donchian_channels", period: 3, output: "upper",
                                  last_triggered_bar_on: "2026-12-22")]
      end

      it "gives the value that high makes" do
        expect(text.squish).to include("Upper band at 1,260")
      end
    end

    context "with a reader in French" do
      let(:locale) { "fr" }

      it "is written in French" do
        expect(html).to include("(22 décembre 2026, 12:04 à New York)", "La journée n'était pas terminée.")
      end
    end
  end

  context "with an alert changed before the email left" do
    it "says nothing of its new condition" do
      alerts.first.change(alerts.first.attributes.slice(*ScreenerCriteria.attribute_names).merge("threshold" => 1))
      expect(described_class.triggered(user, [alerts.first.id]).message).to be_a(ActionMailer::Base::NullMail)
    end
  end

  context "with an alert deleted before the email left" do
    let(:kept) { price_alert(create(:stock, symbol: "KO")) }

    it "tells of the others, or isn't sent", :aggregate_failures do
      ids = [alerts.first.id, kept.id]
      alerts.first.destroy!
      expect(described_class.triggered(user, ids).subject).to eq("KO: SMA (3) is below 2,000.5")

      kept.destroy!
      expect(described_class.triggered(user, ids).message).to be_a(ActionMailer::Base::NullMail)
    end
  end

  context "with an alert set to go off once" do
    let(:alerts) { [price_alert(apple, repeat: false, active: false)] }

    it "says that it is now paused" do
      expect([html, text]).to all(include("This alert was set to go off once. It is now paused."))
    end
  end

  context "with a repeating alert its owner paused before the email left" do
    let(:alerts) { [price_alert(apple, active: false)] }

    it "says nothing of it" do
      expect(html).not_to include("paused")
    end
  end

  context "with several alerts" do
    let(:others) { %w[KO PEP MCD].map { |symbol| create(:stock, symbol: symbol) } }

    it "counts them and names each asset once", :aggregate_failures do
      two = described_class.triggered(user, [price_alert(apple), price_alert(apple, period: 2), price_alert(others.first)])
      expect(two.subject).to eq("3 alerts went off: AAPL, KO")

      three = described_class.triggered(user, [apple, apple, *others.first(2)].map { |asset| price_alert(asset) })
      expect(three.subject).to eq("4 alerts went off: AAPL, KO, PEP")

      four = described_class.triggered(user, [apple, *others].map { |asset| price_alert(asset) })
      expect(four.subject).to eq("4 alerts went off: AAPL, KO, PEP…")
      expect(four.text_part.decoded).to include("4 of your alerts went off:", "(MCD)", "No prices yet")
    end
  end

  context "with a condition that already names the price" do
    let(:alerts) { [price_alert(apple, threshold: nil, compare_kind: "price", compare_output: "value")] }

    it "gives the price once, first" do
      expect(html).to include("Price (close) is above SMA (3) On Dec 22, 2026: Price (close) at 1,234.5, SMA (3) at 1,178.17")
    end
  end

  context "with an account in French" do
    let(:locale) { "fr" }

    it "writes the numbers the French way too", :aggregate_failures do
      expect(mail.subject).to eq("AAPL\u00a0: SMA (3) est en dessous de 2\u202f000,5")
      expect(html).to include("Au 22 décembre 2026 : Prix (clôture) à 1 234,5, SMA (3) à 1 178,17")
      expect(mail.html_part.decoded).to include("/fr/instruments/AAPL")
    end
  end
end
