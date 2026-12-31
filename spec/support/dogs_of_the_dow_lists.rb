# frozen_string_literal: true

# Small Dows in place of the real lists: { year => { members:, yields: or dividends: } }, ten replaced by +size+.
module DogsOfTheDowListsStub
  def stub_dogs_lists(lists, size:, unlisted: {})
    built = lists.to_h do |year, list|
      [year, DogsOfTheDowLists::List.new(year: year, thirty: list.fetch(:members), yields: list[:yields],
                                         dividends: list[:dividends], checked_on: list[:checked_on])]
    end
    stub_const("DogsOfTheDowLists::LISTS", built)
    stub_const("DogsOfTheDowLists::SIZE", size)
    stub_const("DogsOfTheDowLists::UNLISTED", unlisted)
  end

  # { "2026-12-31" => close, or => { close:, dividends:, stock_splits: } }
  def seed_dog(symbol, bars, factory: :stock)
    asset = Asset.find_by(symbol: symbol) || create(factory, symbol: symbol)
    seed_asset_values(asset, bars.keys.map { Date.parse(it) }) do |_date, i|
      bar = bars.values[i]
      bar.is_a?(Hash) ? { open: bar[:close], **bar } : { open: bar, close: bar }
    end
  end
end

RSpec.configure do |config|
  config.include DogsOfTheDowListsStub
end
