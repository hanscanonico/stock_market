# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlertMailer do
  let(:locale) { "en" }
  let(:user) { create(:user, :pro, email: "trader@example.com", locale: locale) }
  let(:mail) { described_class.reached(user, alerts.map(&:id)) }
  let(:bodies) { [Nokogiri::HTML(mail.html_part.decoded).text, mail.text_part.decoded].map(&:squish) }
  let(:alerts) { [reached(symbol: "AAPL", name: "Apple Inc.")] }

  def reached(symbol: nil, name: nil, asset: create(:stock, symbol: symbol, name: name, currency: "USD"), **)
    create(:price_alert, user: user, asset: asset, price: 350, active: false, reached_price: 351.2, reached_on: Date.new(2026, 12, 23),
                         reached_at: Time.utc(2026, 12, 23, 15, 35), reached_zone: "America/New_York", **)
  end

  it "gives the price, its time, what was asked, and a way to stop", :aggregate_failures do
    expect(mail.to).to eq(["trader@example.com"])
    expect(mail.subject).to eq("AAPL: Rose to $351.20")
    expect(bodies).to all(include("A price you were waiting for has been reached:", "Apple Inc. (AAPL)", "Rose to $351.20",
                                  "Dec 23, 2026, 10:35 AM in New York", "You were waiting for $350.00.",
                                  "A price alert goes off once."))
    expect(mail["List-Unsubscribe"].value).to include("/unsubscribe")
    expect(mail.html_part.decoded).to include('/instruments/AAPL"')
  end

  it "leads to the next alert on each asset", :aggregate_failures do
    both = [*alerts, reached(symbol: "MSFT", name: "Microsoft")]
    mail = described_class.reached(user, both.map(&:id))
    links = Nokogiri::HTML(mail.html_part.decoded).css("li a[href*=price_alerts]")

    expect(links.map(&:text)).to eq(["Wait for another price"] * 2)
    expect(links.pluck("href")).to match(both.map { |alert| end_with("/price_alerts/new?asset_id=#{alert.asset_id}&member=true") })
    expect(mail.text_part.decoded).to include(*links.pluck("href").map { |url| "Wait for another price: #{url}" })
  end

  it "leads to all the alerts, for a reader who may have to sign in" do
    expect([mail.html_part.decoded, mail.text_part.decoded]).to all(include("/indicator_alerts?member=true"))
  end

  it "leaves out an alert deleted since, and isn't sent without any", :aggregate_failures do
    gone = reached(symbol: "MSFT", name: "Microsoft").tap(&:destroy!)
    expect(described_class.reached(user, [gone.id, alerts.first.id]).subject).to eq("AAPL: Rose to $351.20")
    expect { described_class.reached(user, [gone.id]).deliver_now }.not_to(change { ActionMailer::Base.deliveries.size })
  end

  context "with a daily close" do
    let(:alerts) { [reached(symbol: "AAPL", name: "Apple Inc.", direction: "fall", reached_at: nil, reached_zone: nil)] }

    it "says so" do
      expect(bodies).to all(include("Fell to $351.20, at the close of Dec 23, 2026"))
    end
  end

  context "with a price touched between two checks" do
    let(:alerts) { [reached(symbol: "AAPL", name: "Apple Inc.", price_at_check: 349.1)] }

    it "says that it is the day's high, and what the price was since" do
      expect(bodies).to all(include("Rose to $351.20, the day's high, seen on Dec 23, 2026, 10:35 AM in New York, with the price back at $349.10"))
    end

    context "with a fall, in French" do
      let(:locale) { "fr" }
      let(:alerts) { [reached(symbol: "AAPL", name: "Apple Inc.", direction: "fall", price_at_check: 353)] }

      it "says the same of the day's low" do
        expect(bodies).to all(include("En baisse à 351,20 $, le plus bas du jour, vu le 23 décembre 2026, 10:35 à New York, le prix étant revenu à 353,00 $"))
      end
    end
  end

  context "with two of the same asset among three" do
    let(:alerts) do
      three = %w[A B C].map { |symbol| reached(symbol: symbol, name: "#{symbol} Inc.") }
      [three.first, reached(asset: three.first.asset, price: 351), *three.drop(1)]
    end

    it "names each asset once, and no more to come" do
      expect(mail.subject).to eq("4 prices reached: A, B, C")
    end
  end

  context "with several, in French" do
    let(:locale) { "fr" }
    let(:alerts) { %w[A B C D].map { |symbol| reached(symbol: symbol, name: "#{symbol} Inc.") } }

    it "counts them and names three", :aggregate_failures do
      expect(mail.subject).to eq("4 prix atteints\u00a0: A, B, C…")
      expect(bodies).to all(include("4 prix que vous attendiez ont été atteints", "D Inc. (D)", "23 décembre 2026"))
    end
  end
end
