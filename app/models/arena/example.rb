# frozen_string_literal: true

module Arena
  # One test everyone can read: a ready-made strategy on its own list, or on the single asset +symbol+.
  class Example
    # Each has prices from well before ten years ago, so all the strategies start on the same day on it.
    ASSETS = %w[SPY QQQ IWM GLD SLV TLT BTC-USD AAPL MSFT NVDA AMZN GOOGL META TSLA AMD INTC].freeze
    REFRESH_AFTER = 6.days # the job runs daily, so each list is renewed once a week

    attr_reader :template, :symbol

    # The lists come first: they are what the overview opens on.
    def self.all
      [nil, *ASSETS].flat_map { |symbol| RuleTemplate.all.map { |template| new(template: template, symbol: symbol) } }
    end

    def self.find(key, symbol = nil)
      all.find { |example| example.template.key == key && example.symbol == symbol }
    end

    # Those with a stored result, each with the day its prices run up to.
    def self.tested
      dates = Backtest.status_succeeded.where.not(example_key: nil)
                      .pluck(:example_key, :example_symbol, :data_through).to_h { |*key, date| [key, date] }
      all.select { |example| dates.key?(example.key.values) }.index_with { |example| dates[example.key.values] }
    end

    def self.find_by_path(params) = all.find { |example| example.path_params == params }

    def initialize(template:, symbol: nil)
      @template = template
      @symbol = symbol
    end

    def name
      symbol ? I18n.t("arena.examples.single.name", name: template.name, asset: asset_in_text) : template.name
    end

    def asset_in_text = I18n.t("arena.examples.assets.#{symbol.downcase}.in_text")

    def path_params
      { slug: template.slug, asset: symbol&.downcase }
    end

    def config
      symbol ? template.config.merge("symbols" => [symbol]) : template.config
    end

    def result
      Backtest.status_succeeded.select("arena_backtests.*").with_last_trade.find_by(key)
    end

    def key
      { example_key: template.key, example_symbol: symbol }
    end

    def due?
      stored = Backtest.status_succeeded.without_series.find_by(key)
      stored.nil? || outdated?(stored) || stored.config != StrategyRegistry.config_for("custom_rules", config)
    end

    private

    # One asset replays in seconds, so its result follows every close and can say where the strategy stands.
    def outdated?(stored)
      return stored.finished_at < REFRESH_AFTER.ago unless symbol

      newest = Asset.where(symbol: symbol).newest_price_date # the day a renewal runs up to
      newest.present? && (stored.data_through.nil? || stored.data_through < newest)
    end
  end
end
