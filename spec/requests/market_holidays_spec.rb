# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stock market holidays" do
  include ActiveSupport::Testing::TimeHelpers

  def html = response.parsed_body

  def status_at(time, path = "/stock-market-holidays")
    travel_to ActiveSupport::TimeZone["America/New_York"].parse(time)
    get path
    html.at_css("#market_status").text.squish
  end

  describe "the top line" do
    it "names the closing day and the next session on the day and the evening before", :aggregate_failures do
      expect(status_at("2027-01-18 10:00")).to eq(
        "New York is closed on Monday, January 18, for Martin Luther King Jr. Day. The next regular session opens on " \
        "Tuesday, January 19 at 9:30 AM."
      )
      expect(status_at("2027-01-15 16:00")).to eq(
        "New York is closed now. New York is closed on Monday, January 18, for Martin Luther King Jr. Day. The next " \
        "regular session opens on Tuesday, January 19 at 9:30 AM."
      )
    end

    it "names the next session on a weekend, and on a closing day beside one", :aggregate_failures do
      expect(status_at("2027-01-09 12:00")).to eq(
        "New York is closed now. The next regular session in New York opens on Monday, January 11 at 9:30 AM."
      )
      expect(status_at("2027-01-01 12:00")).to eq(
        "New York is closed on Friday, January 1, for New Year's Day. The next regular session opens on Monday, " \
        "January 4 at 9:30 AM."
      )
      expect(status_at("2027-01-02 12:00")).to start_with("New York is closed now. The next regular session in New York " \
                                                          "opens on Monday, January 4")
    end

    it "gives the end of a session under way, and of a short one", :aggregate_failures do
      expect(status_at("2027-01-19 09:30")).to eq("New York is open today until 4:00 PM.")
      expect(status_at("2027-11-26 12:59")).to eq("New York is open today until 1:00 PM, an early close.")
      expect(status_at("2027-11-26 13:00")).to eq(
        "New York is closed now. The next regular session in New York opens on Monday, November 29 at 9:30 AM."
      )
      expect(status_at("2027-01-19 09:29")).to start_with("New York is closed now.")
    end

    it "gives French readers Paris first, then New York in their time, across the weeks the clocks differ",
       :aggregate_failures do
      expect(status_at("2027-03-15 10:00", "/fr/stock-market-holidays")).to eq(
        "La Bourse de Paris est ouverte aujourd'hui jusqu'à 17:30. " \
        "La Bourse de New York est ouverte aujourd'hui jusqu'à 21:00, heure de Paris."
      )
      expect(status_at("2027-03-15 08:00", "/fr/stock-market-holidays")).to end_with(
        "La prochaine séance normale à New York ouvre le lundi 15 mars à 14:30, heure de Paris."
      )
      expect(status_at("2027-03-26 10:00", "/fr/stock-market-holidays")).to eq(
        "La Bourse de Paris est fermée le vendredi 26 mars pour le Vendredi saint. La prochaine séance normale ouvre " \
        "le mardi 30 mars à 09:00. La Bourse de New York est fermée le vendredi 26 mars pour le Vendredi saint. " \
        "La prochaine séance normale ouvre le lundi 29 mars à 15:30, heure de Paris."
      )
    end

    it "gives the time it stops being true to the frame that loads it again", :aggregate_failures do
      status_at("2027-01-19 11:00")
      expect(html.at_css("#market_status [data-at]")["data-at"]).to eq("2027-01-19T16:00:00-05:00")
      expect(html.at_css("#martin-luther-king-2028")).to be_present
      expect(html.at_css("#market_holidays_table")).to be_nil

      status_at("2029-02-01 11:00")
      expect(html.at_css("#market_status").text.squish).to eq("")
      expect(html.at_css("h1").text).to eq("Stock Market Holidays")
    end
  end
end
