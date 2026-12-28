# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Classic do
  let(:classics) { described_class.all }

  described_class.all.to_a.each do |classic|
    it "holds only funds that the site follows in #{classic.id}, by a recipe that its form accepts", :aggregate_failures do
      expect(classic.symbols - SymbolsNames::EtfNames::NAMES.keys).to be_empty
      classic.symbols.each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }

      expect(classic.recipe).to be_valid
      expect(classic.recipe_in(classic.full_config)).to have_attributes(to_config: classic.recipe.to_config)
      expect(classic.full_config).to include(classic.config)
    end
  end

  it "puts all the money of a portfolio in its funds" do
    expect(Arena::ClassicPortfolio.all.map { |portfolio| portfolio.recipe.cash_percent }).to all(eq(0))
  end

  it "has words for each of them and for each fund of a portfolio, in both languages" do
    texts = classics.product(%w[name in_text idea]).map { |classic, part| "#{classic.section}.all.#{classic.id}.#{part}" }
    funds = Arena::ClassicPortfolio.all.flat_map(&:symbols).uniq.map { |symbol| "portfolios.funds.#{symbol.downcase}" }

    expect(%i[en fr].product(texts + funds).reject { |locale, key| I18n.exists?("arena.#{key}", locale) }).to be_empty
  end

  it "never shares a key with a strategy, nor an address with another of its kind", :aggregate_failures do
    expect(classics.map(&:id) & Arena::RuleTemplate.all.map(&:key)).to be_empty
    expect(classics.map(&:id).uniq.size).to eq(classics.size)
    expect(classics.map { |classic| [classic.section, classic.slug] }.uniq.size).to eq(classics.size)
    expect(classics.map(&:slug)).to all(match(/\A[a-z0-9-]+\z/))
  end

  it "is due without a result, once a newer close is stored, and once its percentages change", :aggregate_failures do
    portfolio = described_class.find("sixty_forty")
    vti, = %w[VTI BND].map { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
    create(:stock_value, asset: vti, date: Date.new(2025, 4, 30))
    expect(portfolio).to be_due

    create(:arena_backtest, :classic)
    expect(portfolio).not_to be_due
    half = Arena::Mix.build(mix_config("year", "VTI" => 50, "BND" => 50))
    expect(portfolio.class.new(id: portfolio.id, slug: portfolio.slug, recipe: half)).to be_due

    create(:stock_value, asset: vti, date: Date.new(2025, 5, 1))
    expect(portfolio).to be_due
  end

  it "is due once a rotation compares other months, which its recipe alone doesn't hold", :aggregate_failures do
    rotation = described_class.find("stocks_or_bonds")
    spy, = %w[SPY AGG].map { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
    create(:stock_value, asset: spy, date: Date.new(2025, 4, 30))
    create(:arena_backtest, :classic, example_key: "stocks_or_bonds")
    expect(rotation).not_to be_due

    shorter = Arena::Rotation.build(rotation.config.merge("months" => 6))
    expect(rotation.class.new(id: rotation.id, slug: rotation.slug, recipe: shorter)).to be_due
  end
end
