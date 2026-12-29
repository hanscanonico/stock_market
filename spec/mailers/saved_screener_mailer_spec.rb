# frozen_string_literal: true

require "rails_helper"

RSpec.describe SavedScreenerMailer do
  let(:user)  { create(:user, :pro, email: "trader@example.com") }
  let(:asset) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:screener) { create(:saved_screener, :notifying, user: user, name: "Oversold large caps") }

  let(:results) { [{ screener: screener, matches: [{ asset: asset, value: 27.4 }] }] }
  let(:mail) { described_class.new_matches(user, results) }

  it "sends to the user's email" do
    expect(mail.to).to eq(["trader@example.com"])
  end

  it "counts the new matches of every screen in its subject" do
    results.first[:matches] << { asset: create(:stock), value: 28.1 }
    results << { screener: create(:saved_screener, :notifying, user: user), matches: [{ asset: asset, value: 27.4 }] }

    expect(mail.subject).to eq("3 new matches on your saved searches")
  end

  describe "HTML body" do
    subject(:html) { mail.html_part.body.decoded }

    it "includes the screen name" do
      expect(html).to include("Oversold large caps")
    end

    it "includes the condition summary" do
      expect(html).to include("RSI")
    end

    it "links the asset page" do
      expect(html).to include("AAPL")
      expect(html).to include("/instruments/AAPL")
    end

    it "includes the matched value" do
      expect(html).to include(">27.40<")
    end
  end

  context "with an account in French" do
    let(:user) { create(:user, :pro, locale: "fr") }

    it "writes the values the French way", :aggregate_failures do
      expect(mail.html_part.decoded).to include(">27,40<")
      expect(mail.text_part.decoded).to include("RSI (14)\u00a0: 27,40")
    end
  end

  describe "text body" do
    subject(:text) { mail.text_part.body.decoded }

    it "includes the screen name and symbol" do
      expect(text).to include("Oversold large caps")
      expect(text).to include("AAPL")
    end

    it "names the matched value" do
      expect(text).to include("RSI (14): 27.4")
    end
  end
end
