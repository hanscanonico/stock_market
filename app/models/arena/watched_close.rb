# frozen_string_literal: true

module Arena
  # What a rule that watches another instrument may read on a day: its last close known when the traded asset's own
  # close is fixed. Both engines ask it (docs/adr/0068-watched-instruments.md).
  module WatchedClose
    # The newest date of +watched+ that the close of +traded+ on +on+ can know.
    def self.through(watched, traded, on) = Assets::CloseOrder.later?(watched, than: traded) ? on - 1 : on

    # Older than a weekend and one weekday, it counts as missing: a pick waits no longer (ADR 0023).
    def self.fresh?(close_date, through)
      close_date.present? && through - close_date <= 7 &&
        (close_date.tomorrow..through).count(&:on_weekday?) <= Rebalancer::MAX_WEEKDAYS_WAITED
    end

    # { [condition, asset] => state } for the traded +assets+, asking once per date they can know. The block answers
    # +condition+ on +watched+ through that date, as [state, date of the close it read].
    def self.signals(assets, condition, watched:, on:)
      assets.group_by { |asset| watched && through(watched, asset, on) }.flat_map do |day, group|
        state, close_date = (yield(day) if day)
        state = :cant_tell unless fresh?(close_date, day)
        group.map { |asset| [[condition, asset], state] }
      end.to_h
    end
  end
end
