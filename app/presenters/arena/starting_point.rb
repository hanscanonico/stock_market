# frozen_string_literal: true

module Arena
  # A ready-made strategy for a member who has none yet. +test+ is nil without a stored result beside simply holding.
  StartingPoint = Data.define(:template, :test) do
    include BesideHolding

    delegate :key, :name, :pitch, to: :template

    def self.all
      templates = RuleTemplate.all[...self::SHOWN]
      tests = Backtest.examples.without_series.select(:equity, :benchmark).where(example_key: templates.map(&:key))
                      .where.not(benchmark_return_pct: nil).index_by(&:example_key)
      templates.map { |template| new(template: template, test: tests[template.key]) }
    end
  end

  StartingPoint::SHOWN = 4
end
