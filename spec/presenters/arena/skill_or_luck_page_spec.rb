# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SkillOrLuckPage do
  let(:templates) { %w[golden_cross rsi_30_70 breakout macd_crossover rsi_2].map { |key| Arena::RuleTemplate.find(key) } }
  let(:symbols) { %w[SPY QQQ GLD TLT BTC-USD] }

  # Twenty-five tests, of which luck gives about one; a rare one where the block is true, by strategy and asset number.
  def page
    stored = templates.each_with_index.flat_map do |template, row|
      symbols.each_with_index.map do |symbol, column|
        [[template.key, symbol], build_stubbed(:arena_backtest, :example, example_key: template.key, example_symbol: symbol,
                                                                          random_beaten_pct: yield(row, column) ? 97 : 50)]
      end
    end
    described_class.build(Arena::SingleAssetResults.new(templates: templates, stored: stored.to_h))
  end

  it "sees more than luck in many rare tests spread over the strategies and the assets", :aggregate_failures do
    spread = page { |row, column| [0, 1].include?((row + column) % 5) }

    expect(spread.rare.size).to eq(10)
    expect(spread).to be_beyond_luck
  end

  it "sees no more than luck in as many on two assets, or on two strategies", :aggregate_failures do
    expect(page { |_, column| column < 2 }).not_to be_beyond_luck
    expect(page { |row, _| row < 2 }).not_to be_beyond_luck
  end

  it "sees no more than luck in a few" do
    expect(page { |row, column| row == column }).not_to be_beyond_luck
  end
end
