# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Classic do
  let(:classics) { described_class.all }

  def changed(classic, config) = classic.class.new(id: classic.id, slug: classic.slug, config: config)

  described_class.all.to_a.each do |classic|
    it "holds only funds that the site follows in #{classic.id}, by a recipe that its form accepts", :aggregate_failures do
      expect(classic.symbols - SymbolsNames::EtfNames::NAMES.keys).to be_empty
      classic.symbols.each { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }

      expect(classic.recipe).to be_valid
      expect(classic.full_config).to include(classic.recipe.to_config, classic.config.slice("top_n", "months"))
    end
  end

  it "puts all the money of a portfolio in its funds" do
    expect(Arena::ClassicPortfolio.all.map { |portfolio| portfolio.recipe.cash_percent }).to all(eq(0))
  end

  it "starts again on four days over four weeks and chooses every month, as the pages say", :aggregate_failures do
    expect(Arena::ReplayService::LATE_BY).to eq([5, 10, 15, 20])
    expect(Arena::ClassicRotation.all.map { |rotation| rotation.recipe.rebalance }).to all(eq("month"))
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

  it "is recognised in what a user wrote again, with or without trading costs", :aggregate_failures do
    classics.product([false, true]).each do |classic, free|
      expect(described_class.same_as(classic.strategy_key, classic.full_config.merge("frictionless" => free))).to eq(classic)
    end
    expect(described_class.same_as(described_class.find("sixty_forty").strategy_key, mix_config("year", "VTI" => 61, "BND" => 39))).to be_nil
    expect(described_class.same_as("momentum_5d", {})).to be_nil
  end

  it "is due without a result, once a newer close is stored, and once its percentages change", :aggregate_failures do
    portfolio = described_class.find("sixty_forty")
    vti, = %w[VTI BND].map { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
    create(:stock_value, asset: vti, date: Date.new(2025, 4, 30))
    expect(portfolio).to be_due

    create(:arena_backtest, :classic)
    expect(portfolio).not_to be_due
    expect(changed(portfolio, mix_config("year", "VTI" => 50, "BND" => 50))).to be_due

    create(:stock_value, asset: vti, date: Date.new(2025, 5, 1))
    expect(portfolio).to be_due
  end

  it "is due once a rotation compares other months, which its recipe alone doesn't hold", :aggregate_failures do
    rotation = described_class.find("stocks_or_bonds")
    spy, = %w[SPY AGG].map { |symbol| create(:etf, symbol: symbol, asset_values_count: 2) }
    create(:stock_value, asset: spy, date: Date.new(2025, 4, 30))
    create(:arena_backtest, :classic, example_key: "stocks_or_bonds")
    expect(rotation).not_to be_due

    expect(changed(rotation, rotation.config.merge("months" => 6))).to be_due
  end

  it "keeps the funds of a portfolio in its author's order, unless a test held others", :aggregate_failures do
    permanent = described_class.find("permanent")
    expect(permanent.recipe_in(permanent.full_config).symbols).to eq(%w[VTI TLT GLD BIL])
    expect(permanent.recipe_in(mix_config("year", "VTI" => 50, "BND" => 50)).symbols).to eq(%w[VTI BND])
  end
end
