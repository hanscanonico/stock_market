# frozen_string_literal: true

module Arena
  # One example with its stored result.
  class ExamplePage
    attr_reader :example, :result

    delegate :template, :symbol, to: :example
    delegate :pitch, :slug, to: :template

    def self.build(slug:, asset: nil, viewer: nil)
      example = Example.find_by_path(slug: slug, asset: asset)
      stored = example&.result
      raise ActiveRecord::RecordNotFound unless stored

      new(example: example, backtest: stored, viewer: viewer)
    end

    def initialize(example:, backtest:, viewer: nil)
      @example = example
      @viewer = viewer
      @result = BacktestPage.for_example(backtest)
    end

    delegate :name, to: :example

    def lead
      symbol ? I18n.t("arena.examples.single.lead", strategy: template.name, asset: example.asset_in_text) : pitch
    end

    def seo_title
      I18n.t(symbol ? "single_title" : "example_title", scope: "arena.examples.seo", name: name,
                                                        from: result.starts_on.year, to: result.ends_on.year)
    end

    # Only for a single asset: a list can hold several at once.
    def stance = symbol && Stance.after(result.backtest.last_trade)

    # What it would do at the newest price; nil if that can't be said.
    def now = @now ||= SignalsNow.for_test(result.backtest)

    # The visitor's own, if they get the emails.
    def follow = @viewer&.arena_follows&.find_by(example.key)

    def guide = template.article
    def studies = Studies.pages(all_singles)
    def compared? = all_singles.compared.key?(symbol)

    def beat_holding? = result.lead&.positive?

    def form_params
      { template: template.key, config: ({ symbols: [symbol] } if symbol) }.compact
    end

    # The same rules on each single asset.
    def singles
      @singles ||= SingleAssetResults.build(templates: [template])
    end

    # The same rules on every US stock, on the strategy's own page; nil until the study has run.
    def stocks
      return @stocks if defined?(@stocks)

      @stocks = (StrategyOnStocks.build(template) unless symbol)
    end

    # The pages that set it against another strategy, drawn from the same study.
    def pairs = stocks ? StrategyPair.with(template) : []

    # The same test with one of its numbers moved; nil for a list, or until it has been run.
    def settings = @settings ||= SettingTest.of(example)

    # The other strategies on the same list or asset, and an asset's strategy on its whole list.
    def others
      stored = Backtest.status_succeeded.where.not(example_key: nil).pluck(:example_key, :example_symbol)
      candidates = Example.all.select { |other| other.symbol == symbol || other.key == whole_list.key }
      candidates.select { |other| other.key != example.key && stored.include?(other.key.values) }
    end

    private

    def whole_list = Example.new(template: template)
    def all_singles = @all_singles ||= SingleAssetResults.build
  end
end
