# frozen_string_literal: true

module Arena
  # One well-known strategy with its stored result.
  class ClassicPage
    attr_reader :classic, :result

    delegate :name, :in_text, :idea, :section, :form_params, to: :classic

    def self.build(kind, slug:)
      classic = kind.for_slug(slug)
      stored = classic&.result
      raise ActiveRecord::RecordNotFound unless stored

      new(classic: classic, backtest: stored)
    end

    def initialize(classic:, backtest:)
      @classic = classic
      @result = BacktestPage.for_example(backtest)
    end

    def recipe = classic.recipe_in(result.backtest.config)

    # Of those it can hold, by symbol.
    def funds = @funds ||= Asset.where(symbol: recipe.symbols).index_by(&:symbol)

    # Its figures before and since the text that made it known, if it has one.
    def since_the_book = SinceTheBookPage.row_for(classic)

    def others = @others ||= classic.class.tested.keys - [classic]
    def guides = classic.class.guides

    def seo_title
      I18n.t("arena.classics.seo_title", name: name, from: result.starts_on.year, to: result.ends_on.year)
    end
  end
end
