# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArticlesHelper do
  before do
    allow(helper).to(receive(:url_options).and_wrap_original { |original| original.call.merge(LocalizedPath.url_options) })
  end

  describe "#article_percent" do
    it "signs gains and uses a true minus sign for losses" do
      expect(helper.article_percent(12.345)).to eq("+12.3%")
      expect(helper.article_percent(-7.25)).to eq("−7.3%")
    end

    it "drops the sign on request and for values that round to zero" do
      expect(helper.article_percent(12.3, signed: false)).to eq("12.3%")
      expect(helper.article_percent(-0.004)).to eq("0.0%")
      expect(helper.article_percent(0.004)).to eq("0.0%")
    end

    it "prints a dash for a missing value" do
      expect(helper.article_percent(nil)).to eq("—")
    end

    it "follows French number conventions" do
      I18n.with_locale(:fr) do
        expect(helper.article_percent(1234.5)).to eq("+1 234,5 %")
      end
    end
  end

  describe "#article_gap" do
    it "takes as many decimals as it needs not to read as zero", :aggregate_failures do
      expect([12.345, 0.05, 0.031, -0.0082, -0.0044, 0.000004].map { |gap| helper.article_gap(gap) })
        .to eq(["+12.3%", "+0.1%", "+0.03%", "−0.01%", "−0.004%", "+0.000004%"])
      expect(helper.article_gap(0.031, signed: false)).to eq("0.03%")
    end

    it "keeps one decimal for zero" do
      expect([0.0, nil].map { |gap| helper.article_gap(gap) }).to eq(["0.0%", "—"])
    end

    it "starts from the decimals it is given" do
      expect([12.345, 0.031, -0.0044, 0.0].map { |gap| helper.article_gap(gap, precision: 2) }).to eq(["+12.35%", "+0.03%", "−0.004%", "0.00%"])
    end
  end

  describe "#article_money" do
    it "formats amounts in the asset's currency" do
      expect(helper.article_money(64_400)).to eq("$64,400")
      expect(helper.article_money(1_250.5, "EUR", precision: 2)).to eq("€1,250.50")
    end

    it "puts the unit after the amount in French" do
      I18n.with_locale(:fr) { expect(helper.article_money(64_400)).to eq("64 400 $") }
    end
  end

  describe "#article_change_class" do
    it "colors gains and losses but not values that round to zero" do
      expect([helper.article_change_class(3.2), helper.article_change_class(-3.2)]).to eq(%w[article-up article-down])
      expect(helper.article_change_class(-0.01)).to be_nil
    end
  end

  describe "#link_to_article" do
    it "links to the article's slug and title in the current language" do
      expect(helper.link_to_article("how-to-invest-in-stocks"))
        .to eq('<a href="/articles/how-to-invest-in-stocks">How to Invest in Stocks: A Beginner&#39;s Guide</a>')
    end

    it "uses the French slug in French" do
      I18n.with_locale(:fr) do
        expect(helper.link_to_article("how-to-invest-in-stocks", "ce guide"))
          .to eq('<a href="/fr/articles/investir-en-bourse">ce guide</a>')
      end
    end
  end

  describe "#link_to_instrument" do
    it "falls back to the instrument's defined name" do
      expect(helper.link_to_instrument("^GSPC")).to eq('<a href="/instruments/%5EGSPC">S&amp;P 500</a>')
    end

    it "uses the French name on French pages" do
      I18n.with_locale(:fr) { expect(helper.link_to_instrument("GC=F")).to eq('<a href="/fr/instruments/GC=F">Or</a>') }
    end
  end

  describe "#link_to_simulation" do
    it "prefills a monthly simulation, without an absent comparison, and is not loaded on hover" do
      written = helper.link_to_simulation("Simulate", "VOO", amount: 200, start_date: "2016-01-01", data: { turbo_frame: "_top" })
      link = Capybara.string(written).find("a[data-turbo-frame=_top]", text: "Simulate")

      expect(link[:href]).to eq("/investment_simulations?amount=200&asset_symbol=VOO&frequency=monthly&start_date=2016-01-01")
      expect(link["data-turbo-prefetch"]).to eq("false")
    end
  end
end
