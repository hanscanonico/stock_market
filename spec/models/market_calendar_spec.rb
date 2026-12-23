# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketCalendar do
  include ActiveSupport::Testing::TimeHelpers

  def on(date) = described_class.since(date).take_while { |event| event.date == date }

  def paris_hour(date) = on(date).first.starts_at.in_time_zone("Europe/Paris").strftime("%H:%M")

  it "lists the decisions and the expiries in order, from the given day on", :aggregate_failures do
    events = described_class.since(Date.new(2027, 3, 17)).first(5)

    expect(events.map { |event| [event.kind, event.date.iso8601] })
      .to eq([[:fed, "2027-03-17"], [:ecb, "2027-03-18"], [:expiry, "2027-03-19"], [:fed, "2027-04-28"], [:ecb, "2027-04-29"]])
    expect(events.map(&:page).uniq).to eq(%w[/fed-decision-days /ecb-decision-days /triple-witching-days])
  end

  it "gives the hour of each bank in its own city, whichever has changed its clocks", :aggregate_failures do
    expect(on(Date.new(2027, 1, 27)).first.starts_at).to eq(Time.utc(2027, 1, 27, 19))
    expect(on(Date.new(2027, 2, 4)).first.starts_at).to eq(Time.utc(2027, 2, 4, 13, 15))
    expect(on(Date.new(2027, 4, 29)).first.starts_at).to eq(Time.utc(2027, 4, 29, 12, 15))
    expect(paris_hour(Date.new(2027, 1, 27))).to eq("20:00")
    expect(paris_hour(Date.new(2027, 3, 17))).to eq("19:00")
  end

  it "separates the two cities in June 2027, as New York is closed on the third Friday", :aggregate_failures do
    expect(on(Date.new(2027, 6, 17)).map(&:kind)).to eq(%i[expiry_new_york])
    expect(on(Date.new(2027, 6, 18)).map(&:kind)).to eq(%i[expiry_paris])
    expect(on(Date.new(2027, 6, 18)).first.starts_at).to be_nil
  end

  it "stops the expiries in the last year of known decisions, or in the year three months ahead", :aggregate_failures do
    stub_const("FedMeetings::ALL", FedMeetings::ALL.select { |meeting| meeting.date.year <= 2027 })
    stub_const("EcbMeetings::ALL", EcbMeetings::ALL.select { |meeting| meeting.date.year <= 2027 })
    { Date.new(2027, 1, 1) => 2027, Date.new(2027, 9, 30) => 2027, Date.new(2027, 10, 1) => 2028 }.each do |today, last_year|
      travel_to(today)
      expect(described_class.since(today).last.date).to eq(QuarterlyExpiries.third_friday(last_year, 12))
    end
    expect([2027, 2028].map { |year| described_class.decisions_known?(year) }).to eq([true, false])
  end
end
