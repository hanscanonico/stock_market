# frozen_string_literal: true

# How often a set of changes in percent was a rise, and the average change.
ChangeSummary = Data.define(:total, :rise_share, :average) do
  def self.of(changes)
    return new(total: 0, rise_share: nil, average: nil) if changes.empty?

    new(total: changes.size, rise_share: changes.count(&:positive?) * 100.0 / changes.size,
        average: changes.sum / changes.size)
  end
end
