# frozen_string_literal: true

# A small race in place of the real file: one list of +symbols+ for +year+, and the S&P 500's +members+.
module StockPicksRacesStub
  def stub_race(year:, symbols:, members:, weights: nil)
    list = StockPicksRaces::List.new(key: "pub_#{year}", publisher: "Pub", author: "Ann Writer", chosen_by: nil,
                                     published_on: Date.new(year - 1, 12, 10), year: year,
                                     url: "https://example.com/picks", reprinted_on: nil, paywalled: false,
                                     read_at: [], assumed: [], of_two: [],
                                     weights: (weights || symbols.index_with(1)).transform_values(&:to_d))
    stub_const("StockPicksRaces::LISTS", { list.key => list })
    stub_const("StockPicksRaces::RACES", { year => [list] })
    stub_const("StockPicksRaces::SP500", { "members" => members, "changes" => [] })
    list
  end
end

RSpec.configure do |config|
  config.include StockPicksRacesStub
end
