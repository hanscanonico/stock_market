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

    # The block answers +condition+ on +watched+ through a date, as [state, date of the close it read]. +closes+ holds
    # the date of each traded asset's last close: a round's first day trades at it, however old (ADR 0023).
    def self.signals(assets, condition, watched:, on:, closes:, &)
      days = assets.group_by { |asset| watched && through(watched, asset, closes.fetch(asset.id, on)) }
      days.flat_map do |day, group|
        state, close_date = read(day, &)
        group.map do |asset|
          [[condition, asset], missed?(watched, asset, close_date, closes[asset.id]) ? :cant_tell : state]
        end
      end.to_h
    end

    def self.read(day)
      state, close_date = (yield(day) if day)
      [fresh?(close_date, day) ? state : :cant_tell, close_date]
    end

    # On a calendar they share, the watched instrument owes a close on the day of the traded asset's.
    def self.missed?(watched, asset, watched_date, traded_date)
      watched_date && traded_date && watched_date != traded_date && Assets::CloseOrder.same_calendar?(watched, asset)
    end
    private_class_method :read, :missed?
  end
end
