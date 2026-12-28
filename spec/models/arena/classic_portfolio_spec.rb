# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ClassicPortfolio do
  let(:portfolios) { described_class.all }

  described_class.all.to_a.each do |portfolio|
    it "puts all the money of #{portfolio.id} in funds that the site follows", :aggregate_failures do
      expect(portfolio.symbols - SymbolsNames::EtfNames::NAMES.keys).to be_empty
      portfolio.symbols.each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }

      expect(portfolio.mix).to be_valid
      expect(portfolio.mix.cash_percent).to eq(0)
    end
  end

  it "has words for each of them and for each of their funds, in both languages" do
    names = portfolios.map(&:id).product(%w[name in_text idea]).map { |id, part| "all.#{id}.#{part}" }
    funds = portfolios.flat_map(&:symbols).uniq.map { |symbol| "funds.#{symbol.downcase}" }

    expect(%i[en fr].product(names + funds).reject { |locale, key| I18n.exists?("arena.portfolios.#{key}", locale) }).to be_empty
  end

  it "never shares a key with a strategy, nor an address with another portfolio", :aggregate_failures do
    expect(portfolios.map(&:id) & Arena::RuleTemplate.all.map(&:key)).to be_empty
    expect(portfolios.map(&:slug).uniq.size).to eq(portfolios.size)
    expect(portfolios.map(&:slug)).to all(match(/\A[a-z0-9-]+\z/))
  end

  it "is due without a result, once a newer close is stored, and once its percentages change", :aggregate_failures do
    portfolio = described_class.find("sixty_forty")
    vti, = %w[VTI BND].map { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
    create(:stock_value, asset: vti, date: Date.new(2025, 4, 30))
    expect(portfolio).to be_due

    create(:arena_backtest, :portfolio)
    expect(portfolio).not_to be_due
    half = Arena::Mix.build("mix" => %w[VTI BND].map { |symbol| { "symbol" => symbol, "percent" => 50 } }, "rebalance" => "year")
    expect(described_class.new(id: portfolio.id, slug: portfolio.slug, mix: half)).to be_due

    create(:stock_value, asset: vti, date: Date.new(2025, 5, 1))
    expect(portfolio).to be_due
  end
end
