# frozen_string_literal: true

module Arena
  # The pages that compare every single-asset test, or the classic strategies of one kind, by the last part of their
  # address, without those not ready yet.
  module Studies
    extend CachedRead

    WEEKLY_RESULTS = [StockResult, ExitLimitResult, SettingResult].freeze

    def self.pages(singles = SingleAssetResults.build)
      { **Classic.kinds.to_h { |kind| [kind.section, ClassicsPage.build(kind)] },
        "buy-and-hold" => BuyAndHoldPage.build,
        "best-strategy" => BestStrategyPage.build(singles),
        "skill-or-luck" => SkillOrLuckPage.build(singles),
        "signals" => SignalsPage.build(singles),
        "win-rate" => WinRatePage.build(singles),
        "trading-costs" => TradingCostsPage.build(singles),
        "market-falls" => MarketFallsPage.build(singles),
        "last-years-best" => LastYearsBestPage.build(singles),
        "since-the-book" => SinceTheBookPage.build,
        "stop-loss" => ExitLimitPage.build(:stop_loss),
        "take-profit" => ExitLimitPage.build(:take_profit),
        "indicator-settings" => IndicatorSettingsPage.build }.compact
    end

    # For the pages that only link to them: building them all reads thousands of results.
    def self.names = cache_read("arena/studies", renewals, RuleTemplate.all, Date.current) { pages.keys }

    # Moves once a result behind one of them is renewed: a weekly one is then written anew, with a new id.
    def self.renewals
      daily = Backtest.single_asset_tests.or(Backtest.classics).or(Backtest.books)
      [daily.renewal_fingerprint, *WEEKLY_RESULTS.map { |kind| kind.maximum(:id) }].join("/")
    end
    private_class_method :renewals

    # The last day behind each address, with the pairs of strategies: they are drawn from the buy-and-hold study.
    def self.last_dates
      dates = pages.transform_values(&:data_through)
      return dates unless dates.key?("buy-and-hold")

      dates.merge(StrategyPair::ALL.to_h { |pair| ["compare/#{pair.slug}", dates["buy-and-hold"]] })
    end
  end
end
