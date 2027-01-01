# frozen_string_literal: true

# The published lists of each year's stock picks race, and the S&P 500's members the rules rank (ADR 0060).
module StockPicksRaces
  FILE = Rails.root.join("config/stock_picks_races.yml")
  CONFIG = YAML.load_file(FILE, permitted_classes: [Date]).freeze
  DIGEST = Digest::SHA256.file(FILE).hexdigest.first(12)

  # +weights+ is { symbol => share }, equal unless the article gave amounts. The share classes we chose: +assumed+
  # where it names none, +of_two+ where it names two.
  List = Data.define(:key, :publisher, :author, :chosen_by, :published_on, :year, :url, :reprinted_on, :paywalled,
                     :read_at, :assumed, :of_two, :weights) do
    def symbols = weights.keys
  end

  LISTS = CONFIG.fetch("lists").to_h do |key, list|
    weights = list["weights"] || list.fetch("symbols").index_with(1)
    [key, List.new(key: key, publisher: list.fetch("publisher"), author: list["author"], chosen_by: list["chosen_by"],
                   published_on: list.fetch("published_on"), year: list.fetch("year"), url: list.fetch("url"),
                   reprinted_on: list["reprinted_on"], paywalled: list["paywalled"] || false,
                   read_at: list["read_at"].to_a, assumed: list["assumed"].to_a, of_two: list["of_two"].to_a,
                   weights: weights.transform_values(&:to_d).freeze)]
  end.freeze

  RACES = CONFIG.fetch("races").transform_values { |keys| keys.map { LISTS.fetch(it) }.freeze }.freeze

  SP500 = CONFIG.fetch("sp500")

  def self.years = RACES.keys
  def self.lists_of(year) = RACES.fetch(year)
  def self.race?(year) = RACES.key?(year)
  def self.members_year = SP500.fetch("at_the_end_of")

  # The latest race that has begun by +today+, or the first one.
  def self.current_year(today = Date.current) = years.select { it <= today.year }.max || years.min

  # The members at the last close of +year+, rebuilt from the newest list by undoing the changes made since.
  def self.members_at_end_of(year)
    SP500.fetch("changes").select { it.fetch("date").year > year }
         .reduce(SP500.fetch("members")) { |held, change| (held - [change["joined"]]) | [change["left"]].compact }
  end
end
