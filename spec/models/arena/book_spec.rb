# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::Book do
  let(:books) { described_class.all }

  def fund(symbol, from, to = Date.new(2004, 12, 31))
    seed_asset_values(create(:etf, symbol: symbol), (from..to).select(&:on_weekday?)) { |_day, i| { close: 100 + i } }
  end

  it "tests a strategy of the site, dated by a text that a link shows", :aggregate_failures do
    expect(books.map(&:test)).to all(be_a(Arena::ReadyMade))
    expect(books.map { |book| book.source.url }).to all(start_with("https://"))
    expect(books.map(&:published_on)).to eq(books.map(&:published_on).sort)
    expect(books.map(&:published_on)).to all(be < Date.new(2016, 1, 1))
  end

  it "has a name, the rule as written and how the site's test differs, in both languages" do
    keys = books.product(%w[name rule differs date]).map { |book, part| "arena.since_the_book.books.#{book.id}.#{part}" }

    expect(%i[en fr].product(keys).reject { |locale, key| I18n.exists?(key, locale) }).to be_empty
  end

  it "stores its test under a key of its own, without trading costs", :aggregate_failures do
    expect(described_class.keys).to all(start_with(described_class::KEY_PREFIX))
    expect(described_class.keys & [*Arena::Classic.all, *Arena::Example.all].map { |test| test.key[:example_key] }).to be_empty
    expect(books.map(&:full_config)).to all(include("frictionless" => true))
    expect(described_class.find("book_all_weather").test).to eq(Arena::Classic.find("all_weather"))
  end

  it "is found from the strategy's own page, a portfolio or a rotation", :aggregate_failures do
    expect(described_class.of(Arena::Classic.find("golden_butterfly")).id).to eq("golden_butterfly")
    expect(described_class.of(Arena::Classic.find("dual_momentum")).id).to eq("dual_momentum")
    expect([described_class.of(Arena::Classic.find("sixty_forty")), described_class.of(Arena::Example.find("rsi_2", "SPY"))])
      .to eq([nil, nil])
  end

  it "cuts in two on the first of the month after its text came out" do
    expect(described_class.find("book_ninety_ten").splits_on).to eq(Date.new(2014, 4, 1))
  end

  describe "#first_day" do
    let(:portfolio) { described_class.find("book_ninety_ten") }

    it "is the first day on which every fund of a portfolio has its prices", :aggregate_failures do
      fund("SPY", Date.new(2002, 7, 1))
      fund("SHY", Date.new(2002, 7, 30))

      expect(portfolio.first_day).to eq(Date.new(2002, 7, 31))
      expect(portfolio.form_params).to include(starts_on: "2002-07-31", frictionless: true)
    end

    it "is missing while a fund has no prices, and follows those stored since it was asked", :aggregate_failures do
      fund("SPY", Date.new(2002, 7, 1))
      expect(portfolio.first_day).to be_nil

      fund("SHY", Date.new(2002, 7, 30))
      expect(portfolio.first_day).to eq(Date.new(2002, 7, 31))
    end

    it "waits for the months that a rotation ranks, not for what it falls back on, then for the first of a month" do
      fund("SPY", Date.new(2003, 1, 2))
      fund("EFA", Date.new(2003, 2, 3))
      fund("AGG", Date.new(2003, 3, 3))

      expect(described_class.find("book_dual_momentum").first_day).to eq(Date.new(2004, 3, 1))
    end
  end

  describe "#due?" do
    let(:portfolio) { described_class.find("book_ninety_ten") }

    before do
      fund("SPY", Date.new(2002, 7, 1))
      fund("SHY", Date.new(2002, 7, 30))
    end

    def stored(starts_on, **) = create(:arena_backtest, :book, starts_on: starts_on, data_through: Date.new(2004, 12, 31), **)

    it "is due without a test, or with one that starts on another day", :aggregate_failures do
      expect(portfolio).to be_due

      stored(Date.new(2002, 8, 1))
      expect(portfolio).to be_due
    end

    it "isn't due with a test from its first day to the newest close" do
      stored(Date.new(2002, 7, 31))

      expect(portfolio).not_to be_due
    end

    it "is due once a newer close comes in" do
      stored(Date.new(2002, 7, 31), data_through: Date.new(2004, 12, 30))

      expect(portfolio).to be_due
    end

    it "is due with a test of other settings, such as one that counted costs" do
      stored(Date.new(2002, 7, 31), config: portfolio.full_config.merge("frictionless" => false))

      expect(portfolio).to be_due
    end
  end

  it "isn't due while it can't start" do
    expect(described_class.find("book_ninety_ten")).not_to be_due
  end
end
