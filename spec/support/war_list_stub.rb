# frozen_string_literal: true

# Events in place of config/wars_and_attacks.yml, by default named by RBC and LPL:
# { key => { news:, on:, after_close:, lists: } }.
module WarListStub
  def stub_war_list(events)
    stub_const("WarList::EVENTS", events.map do |key, event|
      news = event.fetch(:news).to_date
      WarList::Event.new(key: key.to_s, kind: "war", on: event.fetch(:on, news), news_on: news,
                         after_close: event.fetch(:after_close, false), source: "https://example.com/#{key}",
                         lists: WarList::LISTS.values_at(*event.fetch(:lists, %w[rbc lpl])))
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
