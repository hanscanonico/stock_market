# frozen_string_literal: true

# A move that "What happened next?" looks for in the closes of an asset (docs/adr/0045-what-happened-next.md).
# +up+ is a rise, +size+ a percent or a count of closes.
MarketEvent = Data.define(:kind, :up, :size) do
  def self.find(slug) = MarketEvent::ALL.find { |event| event.slug == slug.to_s }

  def slug = format(MarketEvent::SLUGS.fetch(kind).fetch(direction), size: size)
  def to_param = slug
  def direction = up ? :rise : :fall

  # Each cross counts, as on /golden-death-crosses: a cross only ever follows one of the other kind.
  def episodic? = kind != :cross

  # The alert of config/ready_alerts.yml that goes off on the same closes, if there is one.
  def ready_alert = MarketEvent::READY_ALERTS.dig(kind, direction)
end

MarketEvent::SLUGS = {
  day: { fall: "falls-%<size>s-percent-in-a-day", rise: "rises-%<size>s-percent-in-a-day" },
  week: { fall: "falls-%<size>s-percent-in-a-week", rise: "rises-%<size>s-percent-in-a-week" },
  streak: { fall: "%<size>s-lower-closes-in-a-row", rise: "%<size>s-higher-closes-in-a-row" },
  rsi: { fall: "rsi-under-30", rise: "rsi-over-70" },
  year: { fall: "lowest-close-in-a-year", rise: "highest-close-in-a-year" },
  average: { fall: "crosses-below-200-day-average", rise: "crosses-above-200-day-average" },
  cross: { fall: "death-cross", rise: "golden-cross" }
}.freeze

MarketEvent::READY_ALERTS = {
  rsi: { fall: :rsi_oversold, rise: :rsi_overbought },
  average: { fall: :below_200_day_average, rise: :above_200_day_average },
  cross: { fall: :death_cross, rise: :golden_cross }
}.freeze

MarketEvent::SIZES = { day: [3, 5, 10], week: [5, 10, 15, 20], streak: [5, 7] }.freeze

MarketEvent::ALL = MarketEvent::SLUGS.keys.flat_map do |kind|
  MarketEvent::SIZES.fetch(kind, [nil]).product([false, true]).map do |size, up|
    MarketEvent.new(kind: kind, up: up, size: size)
  end
end.freeze

# The events of each asset that search engines may index (config/market_events.yml).
MarketEvent::INDEXED = YAML.load_file(Rails.root.join("config/market_events.yml")).then do |indexed|
  indexed.fetch("symbols").to_h do |symbol|
    slugs = indexed.fetch("events") + indexed.fetch("more").fetch(symbol, [])
    [symbol, slugs.map { |slug| MarketEvent.find(slug) }.freeze]
  end
end.freeze

# Those of every asset, side by side on the index.
MarketEvent::COMPARED = MarketEvent::INDEXED.values.reduce(:&).freeze
