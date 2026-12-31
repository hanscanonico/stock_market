# frozen_string_literal: true

# How often a set of changes in percent was a rise, and the average change.
ChangeSummary = Data.define(:total, :rise_share, :average) do
  def self.of(changes)
    return new(total: 0, rise_share: nil, average: nil) if changes.empty?

    new(total: changes.size, rise_share: changes.count(&:positive?) * 100.0 / changes.size,
        average: changes.sum / changes.size)
  end

  # The sample standard deviation (÷ n − 1), nil under two changes.
  def self.spread(changes)
    return if changes.size < 2

    mean = changes.sum / changes.size
    Math.sqrt(changes.sum { |change| (change - mean)**2 } / (changes.size - 1))
  end

  # Of the changes that are not in +part+, which is a subset of these.
  def without(part)
    return self if part.total.zero?

    rest = total - part.total
    return ChangeSummary.of([]) if rest.zero?

    ChangeSummary.new(total: rest, rise_share: ((rise_share * total) - (part.rise_share * part.total)) / rest,
                      average: ((average * total) - (part.average * part.total)) / rest)
  end
end
