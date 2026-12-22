# frozen_string_literal: true

module Arena
  # One ready-made strategy with its stored result.
  class ExamplePage
    delegate :name, :pitch, :key, :slug, to: :@template

    attr_reader :result

    def self.build(slug:)
      template = RuleTemplate.all.detect { |candidate| candidate.slug == slug }
      example = template && Backtest.examples.find_by(example_key: template.key)
      raise ActiveRecord::RecordNotFound unless example

      new(template: template, example: example)
    end

    def initialize(template:, example:)
      @template = template
      @result = BacktestPage.for_example(example)
    end

    def guide = @template.article

    def beat_holding? = result.lead&.positive?

    def others
      stored = Backtest.examples.pluck(:example_key)
      (RuleTemplate.all - [@template]).select { |template| stored.include?(template.key) }
    end
  end
end
