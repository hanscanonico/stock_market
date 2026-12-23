# frozen_string_literal: true

module Arena
  # The pages that compare every single-asset test, by the last part of their address, without those not ready yet.
  module Studies
    def self.pages(singles = SingleAssetResults.build)
      { "best-strategy" => BestStrategyPage.build(singles),
        "signals" => SignalsPage.build(singles),
        "win-rate" => WinRatePage.build(singles),
        "trading-costs" => TradingCostsPage.build(singles),
        "market-falls" => MarketFallsPage.build(singles),
        "last-years-best" => LastYearsBestPage.build(singles),
        "stop-loss" => StopLossPage.build,
        "indicator-settings" => IndicatorSettingsPage.build }.compact
    end
  end
end
