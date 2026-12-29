# frozen_string_literal: true

module Arena
  # A trading idea most people have heard of, tested on an asset they know. A visitor changes either in place.
  class TestedIdea
    include BesideHolding

    IDEAS = %w[dip_in_uptrend golden_cross 200_day_average rsi_30_70].freeze
    ASSETS = %w[AAPL NVDA SPY BTC-USD].freeze
    FRAME = "tested_idea"
    GUIDE_FRAME = "guide_idea"
    FRAMES = [FRAME, GUIDE_FRAME].freeze
    STOCKS_FRAME = "tested_stocks"

    class << self
      # Nil until that test has run, and for an idea that the page doesn't offer.
      def build(example = Example.find(IDEAS.first, ASSETS.first), frame: FRAME)
        idea = new(example: example, test: example.result || StockResult.charted.find_by(example.key), frame: frame)
        idea if idea.templates.include?(example.template) && idea.test&.benchmark_value
      end

      def find_by_path(slug:, asset:, frame: FRAME)
        template = RuleTemplate.find(slug.underscore)
        build(Example.new(template: template, symbol: asset.upcase), frame: frame) if template
      end

      # What a visitor can look up: the stocks of the weekly tests, and the few assets tested after every close.
      def searchable
        weekly, daily = [StockResult.charted, Backtest.single_asset_tests].map { it.select(:example_symbol) }
        Asset.where(symbol: weekly).or(Asset.where(symbol: daily))
      end
    end

    attr_reader :example, :test, :frame

    delegate :symbol, :template, :path_params, :form_params, to: :example
    delegate :key, :name, to: :template

    def initialize(example:, test:, frame: FRAME)
      @example = example
      @test = test
      @frame = frame
    end

    def in_guide? = frame == GUIDE_FRAME

    # A guide offers the strategies that it explains.
    def templates = in_guide? ? RuleTemplate.explained_by(template.article) : IDEAS.map { |key| RuleTemplate.find(key) }

    # The same rules on every US stock of the weekly study. Nil until most are tested.
    def on_stocks = @on_stocks ||= StrategyOnStocks.tally(template)

    # The tests one step away: another idea on the same asset, or the same idea on another asset.
    def ideas = tested(templates.map { |template| [template.key, symbol] })
    def assets = tested(ASSETS.map { |symbol| [key, symbol] })

    def stocks_count = @stocks_count ||= StockResult.charted_count

    # The one looked up, nil for one of the page's own.
    def looked_up = (example if ASSETS.exclude?(symbol))

    def asset = @asset ||= Asset.find_by!(symbol: symbol)
    def asset_in_text = own_page? ? example.asset_in_text : asset.processed_name

    # Renewed after every close, with emails when it trades. The weekly tests of the stocks have neither.
    def own_page? = test.is_a?(Backtest)

    def verdict
      return test.lost? ? :lost_level : :level if test.level_with_holding?
      return test.lost? ? :lost_less : :beat if test.beat_holding?

      test.lost? ? :lost : :behind
    end

    def stance = (Stance.after(test.last_trade) if own_page?)

    private

    def tested(pairs)
      (pairs & stored_tests).map { |key, symbol| Example.new(template: RuleTemplate.find(key), symbol: symbol) }
    end

    def stored_tests
      @stored_tests ||= begin
        daily = Backtest.single_asset_tests.where.not(benchmark_return_pct: nil)
        weekly = StockResult.charted.where(example_symbol: symbol)
        [daily, weekly].flat_map { it.pluck(:example_key, :example_symbol) }
      end
    end
  end
end
