# frozen_string_literal: true

module Arena
  # One classic portfolio with its stored result.
  class PortfolioPage
    attr_reader :portfolio, :result

    delegate :name, :in_text, :idea, :slug, :form_params, to: :portfolio

    def self.build(slug:)
      portfolio = ClassicPortfolio.for_slug(slug)
      stored = portfolio&.result
      raise ActiveRecord::RecordNotFound unless stored

      new(portfolio: portfolio, backtest: stored)
    end

    def initialize(portfolio:, backtest:)
      @portfolio = portfolio
      @result = BacktestPage.for_example(backtest)
    end

    def parts = portfolio.parts_in(result.backtest)
    def rebalance = result.backtest.mix.rebalance

    # { part => its fund }
    def holdings
      funds = Asset.where(symbol: parts.map(&:symbol)).index_by(&:symbol)
      parts.index_with { |part| funds[part.symbol] }.compact
    end

    def others = @others ||= ClassicPortfolio.tested.keys - [portfolio]

    def seo_title
      I18n.t("arena.portfolios.seo.portfolio_title", name: name, from: result.starts_on.year, to: result.ends_on.year)
    end
  end
end
