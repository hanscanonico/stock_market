# frozen_string_literal: true

# The wars and attacks that published lists name with a date, and those that count: named by lists built on at least
# two sets of data (docs/adr/0063-wars-and-attacks.md).
module WarList
  FILE = Rails.root.join("config/wars_and_attacks.yml")
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)
  FEWEST_FAMILIES = 2

  List = Data.define(:key, :family, :publisher, :title, :url, :published)

  # +news_on+ is New York's date of the first news; +after_close+ when it came after that day's close.
  Event = Data.define(:key, :kind, :on, :news_on, :after_close, :lists, :source) do
    # The last close before the news is the one of a session before +news_on+, or of +news_on+ itself.
    def started_by?(session_date) = after_close ? session_date <= news_on : session_date < news_on
    def counted? = lists.map(&:family).uniq.size >= FEWEST_FAMILIES
  end

  DATA = YAML.load_file(FILE, permitted_classes: [Date])

  LISTS = DATA.fetch("lists").to_h do |key, list|
    [key, List.new(key: key, family: list.fetch("family", key),
                   **list.slice("publisher", "title", "url", "published").symbolize_keys)]
  end.freeze

  EVENTS = DATA.fetch("events").map do |event|
    news = event.fetch("news")
    Event.new(key: event.fetch("key"), kind: event.fetch("kind"), on: event.fetch("date", news), news_on: news,
              after_close: event.fetch("after_close", false), lists: event.fetch("lists").map { LISTS.fetch(it) },
              source: event.fetch("source"))
  end.sort_by(&:news_on).freeze

  def self.counted = EVENTS.select(&:counted?)
  def self.left_out = EVENTS.reject(&:counted?)
end
