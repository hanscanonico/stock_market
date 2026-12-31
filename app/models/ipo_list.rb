# frozen_string_literal: true

module IpoList
  FILE = Rails.root.join("config/ipos.yml")
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)

  # +offer+ is nil for a direct listing, which sold no shares at a set price.
  Entry = Data.define(:symbol, :first_day, :offer, :listed_as, :source) do
    def direct? = offer.nil?
  end

  ENTRIES = YAML.load_file(FILE, permitted_classes: [Date]).to_h do |symbol, entry|
    [symbol, Entry.new(symbol: symbol, first_day: entry.fetch("first_day"), offer: entry["offer"]&.to_d,
                       listed_as: entry["listed_as"], source: entry.fetch("source"))]
  end.freeze
end
