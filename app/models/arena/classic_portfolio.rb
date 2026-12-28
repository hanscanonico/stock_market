# frozen_string_literal: true

module Arena
  # A well-known mix, from config/arena_portfolios.yml. They all run over the same days, so that they can be compared.
  class ClassicPortfolio
    include ReadyMade

    STARTS_ON = Date.new(2007, 6, 1) # the first month for which all of their funds have prices
    REBALANCE = "year"
    GUIDES = %w[portfolio-rebalancing asset-allocation-diversification].freeze

    attr_reader :id, :slug, :mix

    delegate :parts, :symbols, to: :mix

    def self.all
      @all ||= YAML.load_file(Rails.root.join("config/arena_portfolios.yml")).map do |id, fields|
        rows = fields["parts"].map { |symbol, percent| { "symbol" => symbol, "percent" => percent } }
        new(id: id, slug: fields["slug"], mix: Mix.build("mix" => rows, "rebalance" => REBALANCE))
      end
    end

    def self.find(id) = all.find { |portfolio| portfolio.id == id }
    def self.for_slug(slug) = all.find { |portfolio| portfolio.slug == slug }

    def self.guides = GUIDES.map { |id| Article.find(id) }

    # Those with a stored result, each with the day its prices run up to.
    def self.tested
      dates = Backtest.portfolios.pluck(:example_key, :data_through).to_h
      all.select { |portfolio| dates.key?(portfolio.id) }.index_with { |portfolio| dates[portfolio.id] }
    end

    def initialize(id:, slug:, mix:)
      @id = id
      @slug = slug
      @mix = mix
    end

    def name = text(:name)
    def in_text = text(:in_text)
    def idea = text(:idea)

    def key = { example_key: id, example_symbol: nil }
    def strategy_key = "fixed_mix"
    def config = mix.to_config
    def form_params = { strategy_key: strategy_key, config: config, starts_on: STARTS_ON.iso8601 }

    private

    def text(part) = I18n.t("arena.portfolios.all.#{id}.#{part}")
  end
end
