# frozen_string_literal: true

module Charts
  # Lines that each start at 1 on a day of their own, across the sessions since, one chosen to stand out and each named
  # at its end. Levels, names across and readings are those of Ages, but every line is drawn, and sets the box.
  class NamedLines < Ages
    # In % of the height: names closer than this at the end would cover each other.
    NAME_GAP = 7.0

    End = Data.define(:name, :down, :chosen)

    # +lines+: { name => what 1 became at each session }, +chosen+ one of the names, or nil for none to stand out.
    def initialize(window:, lines:, chosen: nil)
      @lines = lines.transform_values { it.first(window + 1) }
      @chosen_name = chosen
      super(window: window, others: lines.except(chosen).values, chosen: chosen ? lines.fetch(chosen) : [])
    end

    def others = @others.map { path(it) }
    def other_count = @others.size
    def chosen? = !@chosen_name.nil?
    def chosen = (super if chosen?)

    # Without a chosen line, up to the last session of the others.
    def readings
      return super if chosen?

      sessions(last).map { Reading.new(session: it, chosen: nil, middle: middle_line[it], across: across(it)) }
    end

    # The names of the lines drawn to the last session, at their height there, moved apart as little as keeps them
    # from covering each other.
    def ends
      full = @lines.select { |_, line| line.size > @window }
      downs = spread(full.map { |_, line| height_of(line.last) }.sort)
      full.sort_by { |_, line| height_of(line.last) }.zip(downs)
          .map { |(name, _), down| End.new(name: name, down: down, chosen: name == @chosen_name) }
    end

    private

    # Down from the top first, then back up from the bottom of the box if that pushed names out of it.
    def spread(downs)
      apart = downs.each_with_object([]) { |down, placed| placed << [down, (placed.last || -NAME_GAP) + NAME_GAP].max }
      inside = apart.reverse.each_with_object([]) do |down, placed|
        placed << [down, (placed.last || (SIZE + NAME_GAP)) - NAME_GAP].min
      end
      inside.reverse.map { it.round(1) }
    end

    def scale
      @scale ||= Scale.new([1, *@lines.values.flatten].map { Math.log10(it) }, least: 0.1, height: SIZE)
    end
  end
end
