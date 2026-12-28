# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved backtests side by side" do
  include ActiveSupport::Testing::TimeHelpers

  let(:owner) { create(:user) }

  # Each a day after the one before it.
  def saved(*names, **attributes)
    names.map.with_index do |name, day|
      travel_to(Time.utc(2026, 5, 1 + day, 12)) { create(:arena_backtest, :own_rules, name: name, user: owner, **attributes) }
    end
  end

  def compare(*tests) = get(compare_arena_backtests_path(tests: tests.map(&:token).presence))
  def compared = response.parsed_body.css("table tbody th a").map(&:text)
  def ticked = response.parsed_body.css("input[type=checkbox][checked]").pluck("value")

  context "with their owner signed in" do
    before { sign_in owner }

    it "compares the newest five, over the days they share", :aggregate_failures do
      tests = saved(*%w[One Two Three Four Five Six])
      tests.last.update!(equity: [["2025-03-10", 100_000.0], ["2025-03-28", 130_000.0]])
      compare

      expect(compared).to eq(%w[Six Five Four Three Two])
      expect(ticked).to eq(tests.last(5).reverse.map(&:token))
      expect(response.parsed_body.css("input[type=checkbox]").pluck("value")).to eq(tests.reverse.map(&:token))
      expect(main_text).to include("These backtests share the days from Mar 10, 2025 to Mar 28, 2025.", "Buys when RSI (14) is below 30", "$130,000", "$112,000")
      expect(response.body).to include("The best of several backtests looks better than it is")
    end

    it "compares those ticked, and leaves out what isn't a saved result of theirs", :aggregate_failures do
      one, two, three = saved("One", "Two", "Three")
      others = [create(:arena_backtest, :own_rules, name: "Not theirs"), create(:arena_backtest, :own_rules, user: owner),
                create(:arena_backtest, user: owner, name: "Running", status: "running")]
      compare(one, three, *others)

      expect(compared).to contain_exactly("One", "Three")
      expect(ticked).to eq([three, one].map(&:token))
      expect(response.parsed_body.css("input[type=checkbox]").pluck("value")).to eq([three, two, one].map(&:token))
    end

    it "marks the one that paid no trading costs, as the list does", :aggregate_failures do
      paid, free = saved("Paid", "Free")
      free.update!(config: free.config.merge("frictionless" => true))
      [-> { compare(paid, free) }, -> { get arena_backtests_path }].each do |open|
        open.call

        expect(response.parsed_body.css("tbody tr").select { |row| row.text.include?("No fees") }.map { |row| row.at_css("a").text }).to eq(["Free"])
      end
    end

    it "asks for a second one", :aggregate_failures do
      one, = saved("One")
      compare
      expect(main_text).to include("Save at least two finished backtests under a name to compare them here.")
      expect(response.parsed_body.at_css("form[action='#{compare_arena_backtests_path}']")).to be_nil

      saved("Two")
      compare(one)
      expect(main_text).to include("Tick at least two backtests to compare them.")
      expect(ticked).to eq([one.token])
    end

    it "says so if they share no more than a day" do
      saved("One")
      saved("Two", equity: [["2025-03-28", 100_000.0], ["2025-06-30", 90_000.0]])
      compare

      expect(main_text).to include("These backtests have fewer than two days in common, so there is nothing to compare.")
    end

    it "is found from the list once two have a name", :aggregate_failures do
      links = [%w[One], %w[Two]].map do |names|
        saved(*names)
        get arena_backtests_path
        response.parsed_body.css("main a").pluck("href").include?(compare_arena_backtests_path)
      end

      expect(links).to eq([false, true])
    end

    it "speaks French" do
      saved("Un", "Deux")
      get compare_arena_backtests_path, headers: { "Accept-Language" => "fr" }

      expect(main_text).to include("Vos backtests enregistrés, côte à côte", "Ces backtests ont en commun la période du 3 mars 2025 au 28 mars 2025.")
    end
  end

  it "asks a visitor to sign in" do
    compare

    expect(response).to redirect_to(new_user_session_path)
  end
end
