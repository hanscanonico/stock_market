# frozen_string_literal: true

module Arena
  # One example with its stored result.
  class ExamplePage
    attr_reader :example, :result

    delegate :template, :symbol, :form_params, to: :example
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
      symbol ? I18n.t("arena.examples.single.lead", rule: example.rule) : pitch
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
    def studies = Studies.names

    def compared? = symbol.present? && SingleAssetResults.build(symbols: [symbol]).compared.any?

    def beat_holding? = result.lead&.positive?

    def list_helped?
      template.config["category"] == "stock" && result.even_split? &&
        result.even_split_final_value > result.benchmark_final_value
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

    # On how many of them it made more, beside a single asset's test.
    def on_stocks = (StrategyOnStocks.tally(template) if symbol)

    # The pages that set it against another strategy, drawn from the same study.
    def pairs = stocks ? StrategyPair.with(template) : []

    # The same test with one of its numbers moved; nil for a list, or until it has been run.
    def settings = @settings ||= SettingTest.of(example)

    # The other strategies on the same list or asset.
    def others = tested.select { |other| other.symbol == symbol && other.template != template }

    def others_heading
      return I18n.t("arena.examples.others.heading") unless symbol

      I18n.t("arena.examples.others.on_asset", asset: example.asset_in_text)
    end

    # An asset's strategy on its whole list.
    def on_whole_list = (tested.find { |other| other.symbol.nil? && other.template == template } if symbol)

    private

    def tested = @tested ||= Example.tested.keys
  end
end
