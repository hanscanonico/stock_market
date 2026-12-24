# frozen_string_literal: true

module Arena
  # The pages that compare every single-asset test, by the last part of their address, without those not ready yet.
  module Studies
    def self.pages(singles = SingleAssetResults.build)
      { "buy-and-hold" => BuyAndHoldPage.build,
        "best-strategy" => BestStrategyPage.build(singles),
        "skill-or-luck" => SkillOrLuckPage.build(singles),
        "signals" => SignalsPage.build(singles),
        "win-rate" => WinRatePage.build(singles),
        "trading-costs" => TradingCostsPage.build(singles),
        "market-falls" => MarketFallsPage.build(singles),
        "last-years-best" => LastYearsBestPage.build(singles),
        "stop-loss" => ExitLimitPage.build(:stop_loss),
        "take-profit" => ExitLimitPage.build(:take_profit),
        "indicator-settings" => IndicatorSettingsPage.build }.compact
    end

    # The last day behind each address, with the pairs of strategies: they are drawn from the buy-and-hold study.
    def self.last_dates
      dates = pages.transform_values(&:data_through)
      return dates unless dates.key?("buy-and-hold")

      dates.merge(StrategyPair::ALL.to_h { |pair| ["compare/#{pair.slug}", dates["buy-and-hold"]] })
    end
  end
end
