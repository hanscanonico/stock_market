# frozen_string_literal: true

module IpoList
  FILE = Rails.root.join("config/ipos.yml")
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)
  # The oldest a stock can be to be set beside the others: five years, as 1,260 sessions.
  YOUNG_FOR = 5.years

  # +offer+ is nil for a direct listing, which sold no shares at a set price. +returned+: "buyout", "takeover" or
  # "bankruptcy" for a company that had been listed before.
  Entry = Data.define(:symbol, :first_day, :offer, :listed_as, :returned, :source) do
    def direct? = offer.nil?
    def young? = first_day > Date.current - YOUNG_FOR
  end

  ENTRIES = YAML.load_file(FILE, permitted_classes: [Date]).to_h do |symbol, entry|
    [symbol, Entry.new(symbol: symbol, first_day: entry.fetch("first_day"), offer: entry["offer"]&.to_d,
                       listed_as: entry["listed_as"], returned: entry["returned"], source: entry.fetch("source"))]
  end.freeze
end
