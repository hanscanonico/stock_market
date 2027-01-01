# frozen_string_literal: true

module Arena
  # What a rule that watches another instrument may read on a day: its last close known when the traded asset's own
  # close is fixed. Both engines ask it (docs/adr/0068-watched-instruments.md).
  module WatchedClose
    # The newest date of +watched+ that the close of +traded+ on +on+ can know.
    def self.through(watched, traded, on) = Assets::CloseOrder.first?(watched, than: traded) ? on : on - 1

    # Older than a weekend and one weekday, it counts as missing: a pick waits no longer (ADR 0023).
    def self.fresh?(close_date, through)
      close_date.present? && through - close_date <= 7 &&
        (close_date.tomorrow..through).count(&:on_weekday?) <= Rebalancer::MAX_WEEKDAYS_WAITED
    end

    # The block answers +condition+ on +watched+ through a date, as [state, date of the close it read]. +closed_on+
    # names the traded assets with a close on +on+: the watched one owes one too where they share a calendar.
    def self.signals(assets, condition, watched:, on:, closed_on:, &)
      assets.group_by { |asset| watched && through(watched, asset, on) }.flat_map do |day, group|
        state, close_date = read(day, &)
        missing = state == :cant_tell || close_date == on ? Set.new : missed(group, watched, closed_on)
        group.map { |asset| [[condition, asset], missing.include?(asset.id) ? :cant_tell : state] }
      end.to_h
    end

    def self.read(day)
      state, close_date = (yield(day) if day)
      [fresh?(close_date, day) ? state : :cant_tell, close_date]
    end

    def self.missed(group, watched, closed_on)
      sharing = group.select { |asset| Assets::CloseOrder.same_calendar?(watched, asset) }
      sharing.any? ? closed_on.call(sharing).to_set : Set.new
    end
    private_class_method :read, :missed
  end
end
