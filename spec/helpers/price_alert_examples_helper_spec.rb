# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceAlertExamplesHelper do
  def title(symbol)
    start = PriceAlerts::Example::Bar.new(date: Date.new(2026, 9, 25), low: 1, high: 1, close: 1)
    helper.price_alert_example_title(instance_double(PriceAlerts::Example, asset: build_stubbed(:stock, symbol: symbol), start: start))
  end

  it "names the shares that everyone knows, and gives the symbol of the others", :aggregate_failures do
    expect(title("TSLA")).to eq("If you had set an alert on Tesla on September 25")
    expect(title("SPCX")).to eq("If you had set an alert on SPCX on September 25")
  end

  describe "#price_alert_offer_title" do
    def offers(category, symbol, name = "Its name")
      asset = build_stubbed(category, symbol: symbol, name: name)
      %i[en fr].map { |locale| I18n.with_locale(locale) { helper.price_alert_offer_title(asset) } }
    end

    it "calls the asset what people call it", :aggregate_failures do
      expect(offers(:stock, "AAPL")).to eq(["Get an email when Apple reaches your price", "Recevez un e-mail quand Apple atteint votre prix"])
      expect(offers(:crypto, "BTC-USD").last).to eq("Recevez un e-mail quand le bitcoin atteint votre prix")
      expect(offers(:stock, "KO").first).to eq("Get an email when KO reaches your price")
      expect(offers(:stock, "MC.PA", "LVMH").first).to eq("Get an email when LVMH reaches your price")
      expect(offers(:crypto, "SOL-USD", "Solana").first).to eq("Get an email when Solana reaches your price")
    end

    it "gives an index and a commodity the article that they need", :aggregate_failures do
      expect(offers(:index, "^FCHI")).to eq(["Get an email when the CAC 40 reaches your price", "Recevez un e-mail quand le CAC 40 atteint votre prix"])
      expect(offers(:commodity, "GC=F")).to eq(["Get an email when gold reaches your price", "Recevez un e-mail quand l'or atteint votre prix"])
    end

    it "leaves out a name that fits no sentence" do
      expect([offers(:foreign_exchange, "EURUSD=X"), offers(:interest_rate, "^TNX")])
        .to all(eq(["Get an email when the price reaches yours", "Recevez un e-mail quand le cours atteint votre prix"]))
    end
  end
end
