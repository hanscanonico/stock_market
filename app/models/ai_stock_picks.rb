# frozen_string_literal: true

# The stock lists an AI chose for an article, since 2023 (ADR 0071). The two the stock picks race follows are read
# from its file.
module AiStockPicks
  FILE = Rails.root.join("config/ai_stock_picks.yml")
  CONFIG = YAML.load_file(FILE, permitted_classes: [Date]).freeze
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)
  CHECKED_ON = CONFIG.fetch("checked_on")
  NAMES = CONFIG.fetch("names").freeze
  # Companies whose shares were cancelled with nothing for their holders, from that day on, with the source.
  WIPED_OUT = CONFIG.fetch("wiped_out").transform_values { it.fetch("since") }.freeze
  # Closes of stocks not stored here, on the days the lists need: { symbol => { day => close } }.
  CLOSES = CONFIG.fetch("closes").transform_values { |entry| entry.fetch("days").transform_values(&:to_d) }.freeze
  # What a share bought out in cash and stock was worth on the day: { symbol => [day, value] }.
  DEALS = CONFIG.fetch("closes").filter_map do |symbol, entry|
    deal = entry["deal"] or next
    [symbol, [deal.fetch("since"), deal.fetch("cash").to_d + (deal.fetch("shares").to_d * deal.fetch("close").to_d)]]
  end.to_h.freeze
  # Two share classes of one company count as one name.
  SAME_COMPANY = { "GOOG" => "GOOGL" }.freeze

  # +own_start+: the earlier day the publisher counts from. +named_as+: { symbol counted => ticker the article wrote }.
  # +assumed+ and +of_two+ are the share classes we chose where it names none or two.
  List = Data.define(:key, :publisher, :author, :chosen_by, :version, :published_on, :own_start, :url, :continued_at,
                     :about, :weights, :assumed, :of_two, :named_as, :note) do
    def symbols = weights.keys
    def weighted? = weights.values.uniq.size > 1
    def share(symbol) = weights.fetch(symbol) / weights.values.sum
  end

  def self.list(key, entry)
    entry = race_entry(key).merge(entry) if entry["race"]
    weights = entry["weights"] || entry.fetch("symbols").index_with(1)
    List.new(key: key, publisher: entry.fetch("publisher"), author: entry["author"],
             chosen_by: entry.fetch("chosen_by"), version: entry["version"], published_on: entry.fetch("published_on"),
             own_start: entry["own_start"], url: entry.fetch("url"), continued_at: entry["continued_at"],
             about: entry.fetch("about").freeze, weights: weights.transform_values(&:to_d).freeze,
             assumed: entry["assumed"].to_a, of_two: entry["of_two"].to_a, named_as: entry["named_as"].to_h,
             note: entry["note"])
  end

  def self.race_entry(key)
    race = StockPicksRaces::LISTS.fetch(key)
    race.to_h.slice(:publisher, :author, :chosen_by, :published_on, :url, :weights, :assumed, :of_two).stringify_keys
  end

  # Oldest first.
  LISTS = CONFIG.fetch("lists").map { |key, entry| list(key, entry) }.sort_by { [it.published_on, it.key] }.freeze

  def self.symbols = LISTS.flat_map(&:symbols).uniq
  def self.company(symbol) = SAME_COMPANY.fetch(symbol, symbol)

  def self.source(symbol)
    CONFIG.dig("wiped_out", symbol, "source") || CONFIG.dig("closes", symbol, "deal", "source") ||
      CONFIG.dig("closes", symbol, "sources", 0)
  end

  def self.close(symbol, day) = CLOSES.dig(symbol, day)

  def self.deal_value(symbol, on:)
    since, value = DEALS[symbol]
    value if since&.<=(on)
  end
end
