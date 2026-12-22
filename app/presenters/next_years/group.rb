# frozen_string_literal: true

module NextYears
  Group = Data.define(:key, :years) do
    delegate :average, to: :summary

    def total = years.size
    def rises = years.count { |year| year.following.change.positive? }
    def worst = years.map(&:following).min_by(&:change)

    private

    def summary = ChangeSummary.of(years.map { |year| year.following.change })
  end
end
