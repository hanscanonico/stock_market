# frozen_string_literal: true

module Arena
  # A ready-made strategy and the first public text that gave its rule, tested from the first day its funds allow and
  # without trading costs, so that it can be cut in two on that date: docs/adr/0066-since-the-book.md.
  class Book
    include ReadyMade

    KEY_PREFIX = "book_"

    Source = Data.define(:title, :authors, :url)

    attr_reader :id, :test, :published_on, :source

    delegate :strategy_key, :config, to: :test
    delegate :symbols, to: :recipe

    def self.all
      @all ||= YAML.load_file(Rails.root.join("config/arena_books.yml")).map { |id, fields| new(id:, fields:) }
    end

    def self.find(key) = all.find { |book| book.key[:example_key] == key }
    def self.of(test) = all.find { |book| book.test.key == test.key }
    def self.keys = all.map { |book| book.key[:example_key] }

    def initialize(id:, fields:)
      @id = id
      @test = fields["classic"] ? Classic.find(fields["classic"]) : Example.find(fields["example"], fields["asset"])
      @published_on = Date.iso8601("#{fields['published']}-01")
      @source = Source.new(title: fields["title"], authors: fields["authors"], url: fields["url"])
    end

    # The first of the month after it came out: a reader could follow the rule from that day.
    def splits_on = published_on.next_month

    def name = I18n.t("arena.since_the_book.books.#{id}.name")
    def key = { example_key: "#{KEY_PREFIX}#{id}", example_symbol: nil }
    def full_config = StrategyRegistry.config_for(strategy_key, config, frictionless: true)
    def form_params = test.form_params.merge(starts_on: first_day&.iso8601, frictionless: true)

    def due?
      day = first_day
      return false if day.nil?

      stored = result_without_series
      stored.nil? || stored.starts_on != day || outdated?(stored) || stored.config != full_config
    end

    # Its page reads each book's long series once per renewal.
    def renewed = SinceTheBookPage.build

    def rule = I18n.t("arena.since_the_book.books.#{id}.rule")
    def differs = I18n.t("arena.since_the_book.books.#{id}.differs")

    # The first day on which each of its funds has the prices that its rule needs. A rotation chooses again each month
    # counted from its first day, so it starts on the first of a month, as on its own page. Not kept: Book.all lasts.
    def first_day
      firsts = Assets::Value.joins(:asset).where(assets: { symbol: symbols }).group("assets.symbol").minimum(:date)
      earliest = EarliestBacktestStartService.call(agent: agent) if firsts.size == symbols.size
      earliest && starting_month([earliest, *firsts.map { |symbol, first| ready_on(symbol, first) }].max)
    end

    private

    def recipe = @recipe ||= StrategyRegistry.recipe_in(full_config, key: strategy_key)
    def agent = Agent.new(strategy_key: strategy_key, config: full_config)

    # What a rotation falls back on only needs a price; what it ranks needs its months.
    def ready_on(symbol, first)
      symbol == config["refuge"] ? first : first >> agent.strategy.months_needed
    end

    def starting_month(day)
      test.is_a?(ClassicRotation) && day.day != 1 ? day.next_month.beginning_of_month : day
    end
  end
end
