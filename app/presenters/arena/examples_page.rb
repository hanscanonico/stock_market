# frozen_string_literal: true

module Arena
  class ExamplesPage
    attr_reader :examples

    def self.build
      stored = Backtest.examples.index_by(&:example_key)
      new(examples: RuleTemplate.all.filter_map do |template|
        ExamplePage.new(template: template, example: stored[template.key]) if stored.key?(template.key)
      end)
    end

    def initialize(examples:)
      @examples = examples
    end

    def winners_count
      examples.count(&:beat_holding?)
    end
  end
end
