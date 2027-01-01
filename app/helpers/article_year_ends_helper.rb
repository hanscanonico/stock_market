# frozen_string_literal: true

module ArticleYearEndsHelper
  # The block writes the guide's sentences about whole years, left out until the closes give every figure.
  def article_year_end_returns(id, &)
    returns = Article.find(id).year_end_returns
    capture(returns, &) if returns
  end

  def article_annual_rate(returns, symbol, years) = article_percent(returns.rate(symbol, years), signed: false)

  def article_grown_amount(returns, symbol, years, amount:) = (amount * returns.growth(symbol, years)).round(-1)
end
