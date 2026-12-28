# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena studies on the front page" do
  include ActiveSupport::Testing::TimeHelpers

  let(:days) { %w[2022-12-30 2023-12-29 2024-06-28 2024-12-31 2025-12-31] }
  let(:moved) { Array.new(8, 90_000) }
  let(:tests) { %w[golden_cross rsi_30_70 breakout macd_crossover].product(%w[SPY QQQ GLD TLT AAPL]) }

  def store_everything
    %w[sixty_forty permanent dual_momentum sector_rotation].each { |key| create(:arena_backtest, :classic, example_key: key) }
    tests.each_with_index do |(key, symbol), index|
      create(:arena_backtest, :example, :often_right, example_key: key, example_symbol: symbol, winning_trades_count: index % 10,
                                                      sides: { "2024-06-28" => "buy" }, random_beaten_pct: index * 5,
                                                      equity: days.zip([100_000.0, 80_000.0, 90_000.0, 97_000.0, 90_000.0]),
                                                      benchmark: days.zip([100_000.0, 95_000.0, 70_000.0, 110_000.0, 99_000.0]),
                                                      starts_on: Date.new(2022, 12, 30), ends_on: Date.new(2025, 12, 31))
      create(:arena_exit_limit_result, example_key: key, example_symbol: symbol)
      Arena::ExitLimitResult::LIMITS.each do |limit|
        create(:arena_exit_limit_result, example_key: key, example_symbol: symbol, **[limit].to_h)
      end
      create(:arena_setting_result, :with_moves, example_key: key, example_symbol: symbol, moved: moved)
    end
    Arena::StockResult.strategies.each { |key| create(:arena_stock_result, example_key: key) }
  end

  def cards
    response.parsed_body.css("#studies li").to_h { |card| [card.at_css("a")["href"], card.at_css("p").text.squish] }
  end

  before do
    travel_to(Time.utc(2026, 1, 2, 12))
    examples = tests.map { |test| Arena::Example.find(*test) }
    allow(Arena::StockResult).to receive(:stocks).and_return([:one])
    [Arena::ExitLimitResult, Arena::SettingResult].each { |study| allow(study).to receive(:examples).and_return(examples) }
  end

  ["", "/fr"].each do |language|
    it "gives each study with the answer its own page opens with (#{language.presence || '/en'})", :aggregate_failures do
      store_everything
      get "#{language}/alpha-arena"

      answers = cards
      expect(answers.keys).to eq(Arena::Studies.pages.keys.map { |study| "#{language}/alpha-arena/#{study}" })
      expect(answers.size).to eq(13)
      answers.each do |path, answer|
        get path
        expect(response.parsed_body.at_css(".arena-lead").text.squish).to eq(answer)
      end
    end
  end

  it "leaves them out of a switch between round lengths, and out of a site without tests", :aggregate_failures do
    get alpha_arena_path
    expect(response.parsed_body.at_css("#studies")).to be_nil

    store_everything
    get alpha_arena_path(horizon: "week"), headers: { "Turbo-Frame" => "arena_leaderboard" }
    expect(response.parsed_body.at_css("#studies")).to be_nil
  end
end
