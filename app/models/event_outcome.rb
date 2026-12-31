# frozen_string_literal: true

# What followed some days over one horizon: the median change in percent, and how many times the price was higher.
EventOutcome = Data.define(:change, :rises, :total) do
  def self.of(changes) = new(change: Median.of(changes), rises: changes.count(&:positive?), total: changes.size)

  def rise_share
    rises * 100.0 / total if total.positive?
  end
end
