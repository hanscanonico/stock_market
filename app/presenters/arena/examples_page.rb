# frozen_string_literal: true

module Arena
  class ExamplesPage
    attr_reader :examples

    def self.build
      stored = Backtest.examples.index_by(&:example_key)
      new(examples: RuleTemplate.every.filter_map do |template|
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

    def studies = @studies ||= Studies.pages(singles)

    # The same strategies on every US stock; nil until that study has run.
    def on_stocks = studies["buy-and-hold"]

    def idea = @idea ||= TestedIdea.build

    def seo_description
      return I18n.t("arena.examples.seo.description") unless singles.many?

      I18n.t("arena.examples.seo.answer", **singles.counts)
    end

    def winners_line
      return I18n.t("arena.examples.none_yet") if examples.empty?
      return if examples.one?

      return I18n.t("arena.examples.all_won", total: winners.size) if winners.size == examples.size

      I18n.t("arena.examples.winners", count: winners.size, total: examples.size)
    end

    # The stocks that the winners chose from did better than holding all by themselves.
    def list_helped? = winners.any? && winners.all?(&:list_helped?)

    private

    def winners = @winners ||= examples.select(&:beat_holding?)
  end
end
