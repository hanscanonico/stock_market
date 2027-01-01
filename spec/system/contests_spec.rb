# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Contests between friends", :js do
  include ActiveSupport::Testing::TimeHelpers

  let(:saturday) { ActiveSupport::TimeZone["America/New_York"].parse("2027-01-02 12:00") }
  let!(:stocks) do
    %w[Apple Microsoft Nvidia Amazon Alphabet Tesla].each_with_index.map do |name, i|
      create(:stock, symbol: "ST#{i}", name: "#{name} Inc.", current_price_date: Date.new(2026, 12, 31))
    end
  end

  def join_link = find_by_id("contest_join_link").value

  def pick(*symbols)
    picker = find_by_id("contest_player_asset_ids-ts-control")
    symbols.each do |symbol|
      picker.send_keys(symbol)
      find(".ts-dropdown .option", text: "#{symbol} (").click
    end
    expect(page).to have_css(".ts-control .item", count: symbols.size)
  end

  def seed_first_week(contest)
    days = (contest.starts_on..(contest.starts_on + 4)).select { NewYorkSession.trading_day?(it) }
    spy = create(:etf, symbol: "SPY", name: "SPDR S&P 500 ETF")
    seed_asset_values(spy, days) { |_day, i| { close: 100 + i } }
    stocks.each_with_index { |stock, n| seed_asset_values(stock, days) { |_day, i| { close: 100 + (i * (n - 2)) } } }
  end

  before do
    travel_to(saturday)
    accept_cookie_consent
  end

  after { clear_emulated_width }

  it "starts a contest, which a friend joins on a phone with the link alone", :aggregate_failures do
    visit new_contest_path
    fill_in "Name of the contest", with: "Sunday lunch"
    choose "One month"
    click_button "Start the contest"

    expect(page).to have_text("Send this link to your friends").and have_text("Sunday lunch")
    link = join_link

    Capybara.using_session(:phone) do
      emulate_width(390)
      visit link
      expect(page).to have_text("Sunday lunch").and have_text("Picks close when New York opens")
      fill_in "Your nickname", with: "Grandma"
      pick("ST0", "ST1", "ST2", "ST3", "ST4")
      click_button "Join with these five"

      expect(page).to have_text("This link is yours").and have_text("Apple Inc.")
      expect(page_overflow).to eq(0)
    end

    visit current_url
    expect(page).to have_text("Grandma")
    expect(page.html).not_to include("ST0")
  end

  it "copies the link to send" do
    page.driver.browser.execute_cdp("Browser.grantPermissions", permissions: %w[clipboardReadWrite clipboardSanitizedWrite])
    contest = create(:contest)
    visit contest_organiser_path(token: contest.organiser_token)
    click_button "Copy or send"

    expect(page).to have_css(".share-button", exact_text: "Copied!")
    expect(page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])"))
      .to end_with(contest_board_path(token: contest.join_token))
  end

  it "ranks everyone beside the S&P 500 once the first closes are in, on a 320-pixel phone", :aggregate_failures do
    contest = create(:contest, name: "Office", months: 1, starts_on: Date.new(2027, 1, 4), monkey_asset_ids: stocks.last(5).map(&:id),
                               claude_asset_ids: [])
    create(:contest_player, contest: contest, nickname: "Averyveryverylongnic", asset_ids: stocks.first(5).map(&:id))
    create(:contest_player, contest: contest, nickname: "Sam", asset_ids: stocks.last(5).map(&:id))
    seed_first_week(contest)
    travel_to(Time.zone.local(2027, 1, 9, 12))

    emulate_width(320)
    visit contest_board_path(token: contest.join_token)

    expect(page).to have_css("h2", text: "The ranking").and have_text("At the close of Jan 8, 2027")
    expect(all(".contest-ranking tbody tr").map { it.find("th").text })
      .to eq(["Sam", "S&P 500", "The monkey", "Averyveryverylongnic"])
    expect(page).to have_text("S&P 500").and have_text("The monkey")
    expect(page).to have_css(".contest-luck")
    expect(page_overflow).to eq(0)
  end

  context "in French" do
    it "starts a contest that a friend joins in French, whatever the language of the friend's browser", :aggregate_failures do
      visit new_contest_path(locale: "fr")
      fill_in "Nom du concours", with: "Le bureau"
      click_button "Lancer le concours"

      expect(page).to have_text("Envoyez ce lien à vos amis")
      link = join_link

      Capybara.using_session(:phone_fr) do
        emulate_width(390)
        visit link
        fill_in "Votre pseudo", with: "Mamie"
        click_button "Choisir pour moi"

        expect(page).to have_text("Ce lien est le vôtre")
        expect(ContestPlayer.sole.asset_ids.size).to eq(5)
      end
    end
  end
end
