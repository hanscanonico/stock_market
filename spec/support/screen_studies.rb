# frozen_string_literal: true

module ScreenStudies
  # Four stocks tested. +beaten+ is { strategy => on how many of them it made more than holding }.
  def store_screen_studies(beaten)
    stocks = %w[KO PEP MCD NKE]
    templates = beaten.keys.map { |key| Arena::RuleTemplate.find(key) }
    allow(Arena::RuleTemplate).to receive(:all).and_return(templates)
    allow(Arena::StockResult).to receive(:stocks).and_return(create(:stock).then { |stock| Asset.where(id: stock) })
    beaten.each do |key, won|
      stocks.each_with_index do |symbol, i|
        create(:arena_stock_result, example_key: key, example_symbol: symbol, final_value: i < won ? 300_000 : 100_000)
      end
    end
  end
end

RSpec.configure do |config|
  config.include ScreenStudies
end
