# frozen_string_literal: true

module Arena
  # One test everyone can read: a ready-made strategy on its own list, or on the single asset +symbol+.
  class Example
    include ReadyMade

    # Each has prices from well before ten years ago, so all the strategies start on the same day on it.
    ASSETS = %w[SPY QQQ IWM GLD SLV TLT BTC-USD AAPL MSFT NVDA AMZN GOOGL META TSLA AMD INTC].freeze
    REFRESH_AFTER = 6.days # the job runs daily, so each list is renewed once a week

    attr_reader :template, :symbol

    # The lists come first: they are what the overview opens on. A template that names its assets runs on them alone.
    def self.all
      RuleTemplate.every.map { |template| new(template: template) } +
        ASSETS.flat_map { |symbol| RuleTemplate.all.map { |template| new(template: template, symbol: symbol) } }
    end

    def self.find(key, symbol = nil)
      all.find { |example| example.template.key == key && example.symbol == symbol }
    end

    def self.find_by_path(params) = all.find { |example| example.path_params == params }

    def initialize(template:, symbol: nil)
      @template = template
      @symbol = symbol
    end

    def name
      symbol ? I18n.t("arena.examples.single.name", name: template.name, asset: asset_in_text) : template.name
    end

    def asset_in_text = Asset.name_in_text(symbol)
    def rule = template.rule_on(asset_in_text)

    def path_params
      { slug: template.slug, asset: symbol&.downcase }
    end

    def config
      symbol ? template.config.merge("symbols" => [symbol]) : template.config
    end

    def strategy_key = "custom_rules"

    def form_params
      { template: template.key, config: ({ symbols: symbols } if symbol), starts_on: template.starts_on }.compact
    end

    def key
      { example_key: template.key, example_symbol: symbol }
    end

    private

    def symbols = symbol ? [symbol] : template.config["symbols"]

    # A whole list takes minutes.
    def outdated?(stored) = symbols ? super : stored.finished_at < REFRESH_AFTER.ago
  end
end
