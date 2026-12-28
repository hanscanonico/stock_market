# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A first watchlist", :js do
  let(:user) { create(:user) }

  before do
    create(:index, symbol: "^GSPC", name: "S&P 500")
    create(:stock, symbol: "AAPL", name: "Apple Inc.")
    create(:stock, symbol: "AIR.PA", name: "Airbus")
    login_as(user, scope: :user)
    accept_cookie_consent
    emulate_width(390)
    visit watchlist_path
  end

  after { clear_emulated_width }

  def symbols = user.watchlist_items.order(:id).map { |item| item.asset.symbol }
  def star(name) = within("tr", text: name) { find(".watchlist-toggle") }
  def top_of(name) = find("tr", text: name).evaluate_script("this.getBoundingClientRect().top")

  it "starts from the stars of what many people follow, without a move of the list under them", :aggregate_failures do
    expect(page).to have_no_link("Done", exact: false).and have_no_text("Airbus")
    before = top_of("Apple")
    star("S&P 500").click
    expect(page).to have_css("#watchlist_done[role=status]", text: "Done (1)")
    expect(top_of("Apple")).to eq(before)

    star("S&P 500").click
    expect(page).to have_no_link("Done", exact: false)
    star("S&P 500").click
    star("Apple").click
    expect(page).to have_link("Done (2)")
    star("S&P 500").click
    click_link "Done (1)"

    expect(page).to have_link("Scan my watchlist").and have_css("tbody tr", count: 1, text: "Apple Inc.")
    expect(symbols).to eq(["AAPL"])
  end

  it "takes any other asset by its name, one after the other, on the same page", :aggregate_failures do
    [["Airb", "Airbus", "AIR.PA"], ["Apple", "AAPL", "Apple Inc."]].each.with_index(1) do |(typed, name, detail), count|
      find("#watched_symbol + .ts-wrapper .ts-control").click
      find_by_id("watched_symbol-ts-control").send_keys(typed)
      expect(page).to have_css(".ts-dropdown .option.active", text: typed)
      find_by_id("watched_symbol-ts-control").send_keys(:enter)
      click_button "Add"

      expect(page).to have_css("#watchlist_added[role=status]", exact_text: "#{name} is on your watchlist.")
      expect(page).to have_css("tbody tr", count: count).and have_css("tbody tr:last-child", text: detail)
      expect(page).to have_css("[value=Add]:focus").and have_css("#watched_symbol + .ts-wrapper", text: "Choose an asset")
    end
    expect(symbols).to eq(%w[AIR.PA AAPL])

    find("tbody a", text: "Airbus").click
    expect(page).to have_css("h1", text: "Airbus")
    page.go_back
    expect(page).to have_css("tbody tr", count: 2).and have_css("#watchlist_added", exact_text: "")
  end
end
