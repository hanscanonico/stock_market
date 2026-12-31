# frozen_string_literal: true

module DogsOfTheDowLists
  FILE = Rails.root.join("config/dogs_of_the_dow.yml")
  CONFIG = YAML.load_file(FILE, permitted_classes: [Date]).freeze
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)
  SIZE = 10

  # +yields+ ({ symbol => % }) of a published list, highest first; +dividends+ ({ symbol => a year's }) of one to rank.
  List = Data.define(:year, :thirty, :yields, :dividends, :checked_on) do
    def published? = yields.present?
    def symbols = thirty | yields&.keys.to_a
  end

  Unlisted = Data.define(:symbol, :name, :closes, :dividends) do
    def change(year)
      start = closes[year - 1]
      finish = closes[year]
      paid = dividends[year]
      (((finish + paid).to_d / start).to_f - 1) * 100 if start && finish && paid
    end
  end

  LISTS = CONFIG.fetch("lists").to_h do |year, list|
    members = CONFIG.dig("members", "changes").select { |change| change.fetch("date").year < year }
                    .reduce(CONFIG.dig("members", "first")) { |held, change| held - change["left"] + change["joined"] }
    dividends = list["dividends"]&.transform_values { it.fetch("annual").to_d }
    [year, List.new(year: year, thirty: members.sort.freeze, yields: list["yields"]&.transform_values(&:to_d),
                    dividends: dividends, checked_on: list["checked"])]
  end.freeze

  UNLISTED = CONFIG.fetch("unlisted").to_h do |symbol, entry|
    closes, dividends = entry.values_at("closes", "dividends").map { |by_year| by_year.transform_values(&:to_d) }
    [symbol, Unlisted.new(symbol: symbol, name: entry.fetch("name"), closes: closes, dividends: dividends)]
  end.freeze

  def self.symbols = LISTS.values.flat_map(&:symbols).uniq - UNLISTED.keys
  # Those that can be in the ten of the year under way or of the next one.
  def self.candidates = LISTS.values.last(2).flat_map { [*it.yields&.keys, *it.dividends&.keys] }
end
