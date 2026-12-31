# frozen_string_literal: true

module Sitemaps
  # The page of /then-and-now and its ready pairs. A visitor's own pair is never listed.
  module ThenAndNowPages
    PATH = "/then-and-now"

    def self.entries(newest_bar_dates)
      pairs = ThenAndNow::ReadyPair::ALL.filter_map do |pair|
        date = newest_bar_dates.values_at(*pair.symbols).then { |dates| dates.min if dates.all? }
        ["#{PATH}/#{pair.slug}", { priority: "0.7", changefreq: "daily", lastmod: date }] if date
      end
      { PATH => { priority: "0.7", changefreq: "weekly" }, **pairs.to_h }
    end
  end
end
