# frozen_string_literal: true

module HalfYears
  Side = Data.define(:key, :changes) do
    delegate :average, to: :summary

    def total = changes.size
    def rises = changes.count(&:positive?)
    def falls = changes.count(&:negative?)
    def last(count) = with(changes: changes.last(count))
    def grown(amount) = changes.reduce(amount) { |sum, change| sum * (1 + (change / 100)) }

    private

    def summary = ChangeSummary.of(changes)
  end
end
