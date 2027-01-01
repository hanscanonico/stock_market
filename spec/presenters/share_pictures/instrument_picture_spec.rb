# frozen_string_literal: true

require "rails_helper"

RSpec.describe SharePictures::InstrumentPicture do
  let(:view) { ApplicationController.helpers }
  let(:stock) { create(:stock, symbol: "NVDA", name: "NVIDIA Corporation") }

  def seed(asset, closes)
    seed_asset_values(asset, closes.keys) { |date, _i| { close: closes.fetch(date) } }
  end

  def card(asset = stock, locale: :en) = I18n.with_locale(locale) { described_class.find(symbol: asset.symbol).card(view) }

  context "with a close a year before the last one" do
    before { seed(stock, Date.new(2025, 12, 19) => 150.0, Date.new(2025, 12, 22) => 100.0, Date.new(2026, 12, 22) => 80.0) }

    it "draws the year from that close, with its change and the date of the last one", :aggregate_failures do
      expect(card.title).to eq("NVIDIA Corporation")
      expect(card.dates).to eq("Close of Dec 22, 2026")
      expect(card.figures).to eq([SharePictures::Card::Figure.new(label: "Over one year", value: "−20.0%", tone: "negative", color: nil)])
      expect(card.chart.lines.sole.points.map(&:first)).to eq([Date.new(2025, 12, 22), Date.new(2026, 12, 22)])
      expect(card.chart).to have_attributes(baseline: 100.0, from: "Dec 22, 2025", to: "Dec 22, 2026")
      expect(card.chart.lines.sole.color).to eq(Charts::OptionsBuilderService::TERRACOTTA)
    end

    it "writes them in French", :aggregate_failures do
      french = card(locale: :fr)

      expect(french.figures.sole).to have_attributes(label: "Sur un an", value: "−20,0\u00a0%")
      expect(french.dates).to eq("Clôture du 22 décembre 2026")
    end

    it "moves its address once a new close is in" do
      picture = described_class.find(symbol: "NVDA")
      expect { seed(stock, Date.new(2026, 12, 23) => 81.0) }.to change { described_class.find(symbol: "NVDA").version }
        .from(picture.version).to("1.20261223")
    end
  end

  it "counts from the first close of a younger stock, and says so" do
    seed(stock, Date.new(2026, 3, 2) => 50.0, Date.new(2026, 12, 22) => 50.04)

    expect(card.figures.sole).to have_attributes(label: "Since Mar 2, 2026", value: "+0.1%", tone: "positive")
  end

  it "gives no direction to a change that rounds to nothing" do
    seed(stock, Date.new(2025, 12, 22) => 100.0, Date.new(2026, 12, 22) => 99.96)

    expect([card.figures.sole.value, card.figures.sole.tone, card.chart.lines.sole.color])
      .to eq(["0.0%", "unchanged", Charts::OptionsBuilderService::INK_MUTED])
  end

  it "counts a rate's change in points" do
    rate = create(:interest_rate, symbol: "^TNX")
    seed(rate, Date.new(2025, 12, 22) => 4.5, Date.new(2026, 12, 22) => 4.0)

    expect(card(rate).figures.sole).to have_attributes(value: "-0.50 pt", tone: "negative")
  end

  it "has nothing to draw from a single close" do
    seed(stock, Date.new(2026, 12, 22) => 80.0)

    expect(card).to be_nil
  end
end
