# frozen_string_literal: true

# Bars the source keeps on a wrong scale, put right by a factor (config/symbols/rescaled_bars.yml, ADR 0009).
class BarRescale < Data.define(:from, :through, :factor, :volume_factor, :jump_on, :jump)
  PRICE_FIELDS = %i[open high low close].freeze
  JUMP_TOLERANCE = 0.005

  def self.load(path)
    YAML.load_file(path, permitted_classes: [Date]).to_h do |symbol, entries|
      [symbol, entries.map { |attrs| from_attributes(symbol, attrs) }.freeze]
    end.freeze
  end

  def self.from_attributes(symbol, attrs)
    raise ArgumentError, "#{symbol}: a rescale cites its source" if attrs["source"].blank?

    new(from: attrs["from"], through: attrs.fetch("through"), jump_on: attrs.fetch("jump_on"),
        factor: decimal(attrs.fetch("factor")), volume_factor: decimal(attrs.fetch("volume_factor", 1)),
        jump: decimal(attrs.fetch("jump")))
  end

  def self.decimal(value) = BigDecimal(value.to_s)

  REGISTRY = load(Rails.root.join("config/symbols/rescaled_bars.yml"))

  # Each check reads the rows as given, before any rescale, so a source that mends its bars is never rescaled twice.
  def self.apply(symbol, rows)
    due = self::REGISTRY.fetch(symbol, []).select { |rescale| rescale.due?(rows) }
    return rows if due.empty?

    rows.map do |row|
      due.select { |rescale| rescale.cover?(row[:date]) }.inject(row) { |rescaled, rescale| rescale.applied(rescaled) }
    end
  end

  def cover?(date) = date <= through && (from.nil? || date >= from)

  # The source still gives the jump the rescale corrects, from the bar before jump_on to jump_on.
  def due?(rows)
    before, on = rows.select { |row| row[:close] }.sort_by { |row| row[:date] }.each_cons(2)
                     .find { |_, row| row[:date] == jump_on }
    on.present? && ((on[:close].to_d / before[:close].to_d / jump) - 1).abs <= JUMP_TOLERANCE
  end

  def applied(row)
    row.merge(PRICE_FIELDS.index_with { |field| row[field] && (row[field].to_d * factor) },
              volume: row[:volume] && (row[:volume] * volume_factor).round)
  end
end
