# frozen_string_literal: true

module Arena
  # A ready-made strategy for a member who has none yet. +test+ is nil without a stored result beside simply holding.
  StartingPoint = Data.define(:template, :test) do
    delegate :key, :name, :pitch, to: :template

    def self.all
      templates = RuleTemplate.all[...self::SHOWN]
      tests = Backtest.examples.without_series.select(:equity, :benchmark).where(example_key: templates.map(&:key))
                      .where.not(benchmark_return_pct: nil).index_by(&:example_key)
      templates.map { |template| new(template: template, test: tests[template.key]) }
    end

    # The stake with its rules and simply held, at the end of each month.
    def chart
      own, held = [test.equity, test.benchmark].map(&:to_h)
      month_ends = (own.keys & held.keys).index_by { |day| day.first(7) }.values
      Charts::Growth.new([[test.starts_on, [Backtest::STAKE.to_f] * 2],
                          *month_ends.map { |day| [day.to_date, [own[day], held[day]]] }])
    end
  end

  StartingPoint::SHOWN = 4
end
