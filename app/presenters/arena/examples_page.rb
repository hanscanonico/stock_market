# frozen_string_literal: true

module Arena
  class ExamplesPage
    attr_reader :examples

    def self.build
      stored = Backtest.examples.index_by(&:example_key)
      new(examples: RuleTemplate.all.filter_map do |template|
        next unless stored.key?(template.key)

        ExamplePage.new(example: Example.new(template: template), backtest: stored[template.key])
      end)
    end

    def initialize(examples:)
      @examples = examples
    end

    def singles
      @singles ||= SingleAssetResults.build
    end

    def win_rates = @win_rates ||= WinRatePage.build(singles)
    def signals? = SignalsPage.build(singles).present?
    def market_falls? = MarketFallsPage.build(singles).present?
    def stop_loss_tests? = StopLossPage.build.present?
    def settings_tests? = IndicatorSettingsPage.build.present?

    def seo_description
      return I18n.t("arena.examples.seo.description") unless singles.many?

      I18n.t("arena.examples.seo.answer", **singles.counts)
    end

    def winners_line
      return I18n.t("arena.examples.none_yet") if examples.empty?
      return if examples.one?

      winners = examples.count(&:beat_holding?)
      return I18n.t("arena.examples.all_won", total: winners) if winners == examples.size

      I18n.t("arena.examples.winners", count: winners, total: examples.size)
    end
  end
end
