# frozen_string_literal: true

# What a central bank decided on its policy rate, in percent. The rate is nil until the decision is known.
RateDecision = Data.define(:date, :rate, :previous) do
  # +rates+ gives, for each year, the rate set on each day ("12-17" => 2.75).
  def self.list(rates, before:)
    rows = rates.flat_map { |year, days| days.map { |day, rate| [Date.iso8601("#{year}-#{day}"), rate] } }
    [[nil, before], *rows].each_cons(2)
                          .map { |(_, previous), (date, rate)| new(date: date, rate: rate, previous: previous) }
                          .freeze
  end

  def kind = ({ 1 => :raised, 0 => :held, -1 => :cut }.fetch(rate <=> previous) if rate && previous)
end
