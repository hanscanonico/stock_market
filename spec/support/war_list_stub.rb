# frozen_string_literal: true

# Events in place of config/wars_and_attacks.yml, each named by the first two lists: { key => { news:, after_close: } }.
module WarListStub
  def stub_war_list(events)
    lists = WarList::LISTS.values.first(WarList::FEWEST_LISTS)
    stub_const("WarList::EVENTS", events.map do |key, event|
      WarList::Event.new(key: key.to_s, kind: "war", news_on: event.fetch(:news).to_date,
                         after_close: event.fetch(:after_close, false), lists: lists, source: "https://example.com/#{key}")
    end.sort_by(&:news_on))
  end

  # A rise of 1 a session from 100, but for a fall of 20 after session 100 and the way back; returns the dates.
  def seed_war_market(sessions: 600, from: Date.new(2020, 1, 6))
    closes = Array.new(sessions) do |session|
      if session <= 100 then 100 + session
      elsif session <= 120 then 300 - session
      else 60 + session
      end
    end
    seed_sp500(from, *closes)
  end
end

RSpec.configure do |config|
  config.include WarListStub
end
