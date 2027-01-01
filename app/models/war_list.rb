# frozen_string_literal: true

# The wars and attacks that at least two published lists name (docs/adr/0063-wars-and-attacks.md).
module WarList
  FILE = Rails.root.join("config/wars_and_attacks.yml")
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)
  # config/wars_and_attacks.yml holds no event that fewer lists name (held by spec/models/war_list_spec.rb).
  FEWEST_LISTS = 2

  List = Data.define(:key, :publisher, :title, :url, :published)

  # +news_on+ is New York's date of the first news; +after_close+ when it came after that day's close.
  Event = Data.define(:key, :kind, :news_on, :after_close, :lists, :source) do
    # The last close before the news is the one of a session before +news_on+, or of +news_on+ itself.
    def started_by?(session_date) = after_close ? session_date <= news_on : session_date < news_on
  end

  DATA = YAML.load_file(FILE, permitted_classes: [Date])

  LISTS = DATA.fetch("lists").to_h do |key, list|
    [key, List.new(key: key, **list.slice("publisher", "title", "url", "published").symbolize_keys)]
  end.freeze

  EVENTS = DATA.fetch("events").map do |event|
    Event.new(key: event.fetch("key"), kind: event.fetch("kind"), news_on: event.fetch("news"),
              after_close: event.fetch("after_close", false), lists: event.fetch("lists").map { LISTS.fetch(it) },
              source: event.fetch("source"))
  end.sort_by(&:news_on).freeze
end
