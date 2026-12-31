# frozen_string_literal: true

module Sitemaps
  # The page of /what-happened-next and the questions on it that search engines may index.
  module Questions
    PATH = "/what-happened-next"
    # Enough for the 200-day average of every chosen question.
    FEWEST_CLOSES = AverageGaps::SLOW + 1

    def self.entries(newest_bar_dates)
      answered = Asset.where(symbol: MarketEvent::INDEXED.keys, asset_values_count: FEWEST_CLOSES..).pluck(:symbol)
      listed = MarketEvent::INDEXED.select { |symbol, _| answered.include?(symbol) && newest_bar_dates[symbol] }
      questions = listed.flat_map do |symbol, events|
        events.map do |event|
          ["#{PATH}/#{UrlPathEncoding.encode_path_segment(symbol)}/#{event.slug}",
           { priority: "0.6", changefreq: "daily", lastmod: newest_bar_dates[symbol] }]
        end
      end
      { PATH => { priority: "0.7", changefreq: "weekly" }, **questions.to_h }
    end
  end
end
