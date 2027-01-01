# frozen_string_literal: true

module MarketEvents
  # How often chance alone makes one of several questions on shares of rises rare, drawing one group of ordinary days
  # per kind of case for every horizon, with rare counts from the binomial odds (docs/adr/0067-fed-rate-cycles.md).
  class ManyQuestions
    DRAWS = 10_000

    # +rises+: { horizon => for each ordinary day that every horizon reaches, whether it was higher then };
    # +any+: { horizon => the share of all ordinary days higher then }; +sizes+: [{ horizon => cases known }] per kind.
    def initialize(rises:, any:, sizes:)
      @rises = rises
      @any = any
      @questions = sizes.flat_map.with_index { |kind, index| kind.map { |horizon, size| [index, horizon, size] } }
    end

    # { horizon => for each close that every horizon reaches, whether the close that many sessions on was higher }
    def self.rises(closes, horizons)
      days = closes.size - horizons.values.max.to_i
      horizons.transform_values { |sessions| Array.new(days) { closes[it + sessions] > closes[it] } }
    end

    def count = @questions.size

    # In %, of DRAWS groups.
    def share(random)
      days = @rises.values.first.each_index.to_a
      rare = @questions.map { |_, horizon, size| rare_counts(horizon, size) }
      lucky = Array.new(DRAWS) { draw(days, random) }.count do |counts|
        counts.each_with_index.any? { |count, index| rare[index].include?(count) }
      end
      lucky * 100.0 / DRAWS
    end

    private

    def draw(days, random)
      groups = @questions.map(&:first).uniq.index_with { |kind| days.sample(largest(kind), random: random) }
      @questions.map { |kind, horizon, size| groups.fetch(kind).take(size).count { @rises.fetch(horizon)[it] } }
    end

    def largest(kind) = @questions.select { it.first == kind }.map(&:last).max

    # The counts of rises among +size+ days as far out, on their side of any day, as Chance calls rare.
    def rare_counts(horizon, size)
      any = @any.fetch(horizon)
      rise = any / 100.0
      odds = (0..size).map { |count| ways(size, count) * (rise**count) * ((1 - rise)**(size - count)) }
      (0..size).select do |count|
        far = count * 100.0 / size >= any ? odds[count..].sum : odds[..count].sum
        far * 100 <= Chance::RARE_SHARE
      end
    end

    def ways(size, count) = (1..count).reduce(1) { |product, step| product * (size - count + step) / step }
  end
end
