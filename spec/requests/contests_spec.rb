# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Contests between friends" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:saturday) { ActiveSupport::TimeZone["America/New_York"].parse("2027-01-02 12:00") }
  let(:stocks) { Array.new(10) { |i| create(:stock, symbol: "PICK#{i}", name: "Pickable #{i}", current_price_date: Date.new(2026, 12, 31)) } }

  def stamped(params) = params.merge(SignupBotTrap::STAMP_PARAM => SignupBotTrap.stamp(now: 1.hour.ago))

  def start(name: "Sunday lunch", **extra)
    post contests_path, params: stamped("contest" => { name: name, length: "three_months", starts_on: "2027-01-04" }, **extra)
  end

  def join(contest, nickname, picks, **extra)
    post contest_entries_path(token: contest.join_token),
         params: stamped("contest_player" => { nickname: nickname, asset_ids: picks.map(&:id) }, **extra)
  end

  def body = response.parsed_body

  before { travel_to(saturday) }

  describe "the page that starts one" do
    it "is for search engines, with its own share card", :aggregate_failures do
      get new_contest_path
      expect(body.at_css('meta[name="robots"]')).to be_nil
      expect(body.at_css('meta[property="og:image"]')["content"]).to include("/share/contest-en.png")
      expect(body.at_css("select#contest_starts_on option[selected]")["value"]).to eq("2027-01-04")
    end

    it "starts a contest and opens the organiser's page", :aggregate_failures do
      start
      contest = Contest.sole
      expect(contest).to have_attributes(name: "Sunday lunch", months: 3, starts_on: Date.new(2027, 1, 4),
                                         ends_on: Date.new(2027, 4, 2))
      expect(response).to redirect_to(contest_organiser_path(token: contest.organiser_token))
    end

    it "keeps the language of the page it was started from, for every link", :aggregate_failures do
      post contests_path(locale: "fr"), params: stamped("contest" => { name: "Le bureau", length: "year", starts_on: "2027-01-04" }),
                                        headers: { "Accept-Language" => "en-US,en" }
      contest = Contest.sole
      expect(contest.locale).to eq("fr")
      get contest_board_path(token: contest.join_token), headers: { "Accept-Language" => "en-US,en" }
      expect(body.at_css("html")["lang"]).to eq("fr")
      get contest_board_path(token: "made-up"), headers: { "Accept-Language" => "en-US,en" }
      expect(body.at_css("html")["lang"]).to eq("en")
    end

    it "answers a bot with the empty form, and keeps nothing", :aggregate_failures do
      start(SignupBotTrap::HONEYPOT_PARAM => "http://spam.example")
      expect(response).to redirect_to(new_contest_path)
      expect(Contest.count).to eq(0)
    end

    it "refuses a name with a link", :aggregate_failures do
      start(name: "see spam.com")
      expect(response).to have_http_status(:unprocessable_content)
      expect(body.text).to include("can't hold a link")
    end

    it "counts a contest started, with its length only, once analytics are accepted", :aggregate_failures do
      allow(PosthogSettings).to receive(:key).and_return("phc_test")
      expect { start }.not_to have_enqueued_job(FunnelEventJob)

      cookies[AnalyticsConsent::COOKIE] = AnalyticsConsent::ACCEPTED
      expect { start(name: "Office") }.to have_enqueued_job(FunnelEventJob).with(
        hash_including(event: "contest_started", properties: { length: "three_months", "$process_person_profile": false })
      )
    end
  end

  describe "the link everyone gets" do
    let(:contest) { create(:contest, name: "Sunday lunch", starts_on: Date.new(2027, 1, 4)) }

    it "lets a friend join with a nickname and five picks", :aggregate_failures do
      join(contest, "Grandma", stocks.first(5))
      player = ContestPlayer.sole
      expect(player).to have_attributes(nickname: "Grandma", asset_ids: stocks.first(5).map(&:id))
      expect(response).to redirect_to(contest_player_path(token: player.token))
    end

    it "picks five for a friend who asks" do
      stocks
      join(contest, "Sam", [], pick_for_me: "1")
      expect(ContestPlayer.sole.asset_ids.size).to eq(5)
    end

    it "shows who has joined and never their picks before the start", :aggregate_failures do
      join(contest, "Grandma", stocks.first(5))
      get contest_board_path(token: contest.join_token)
      expect(body.text).to include("Grandma")
      expect(response.body).not_to include("PICK0", "Pickable 0", stocks.first.id.to_s.then { "value=\"#{it}\"" })
    end

    it "shows everyone's picks once New York has opened on the first day", :aggregate_failures do
      join(contest, "Grandma", stocks.first(5))
      travel_to(contest.locks_at)
      get contest_board_path(token: contest.join_token)
      expect(body.text).to include("Pickable 0 (PICK0)", "Grandma")
    end

    it "keeps analytics, search engines and other sites out", :aggregate_failures do
      allow(PosthogSettings).to receive(:key).and_return("phc_test")
      get contest_board_path(token: contest.join_token)
      expect(body.at_css('meta[name="posthog-key"]')).to be_nil
      expect(body.at_css('meta[name="sentry-dsn"]')).to be_nil
      expect(body.at_css(".cookie-banner")["data-measurement-id"]).to be_blank
      expect(body.at_css('meta[name="referrer"]')["content"]).to eq("strict-origin")
      expect(body.at_css('meta[name="robots"]')["content"]).to eq("noindex")
      expect(response.headers["X-Robots-Tag"]).to eq("noindex")
      expect(response.headers["Cache-Control"]).to include("no-store")
    end

    it "names neither the contest nor the token in its title or its preview", :aggregate_failures do
      get contest_board_path(token: contest.join_token)
      titles = [body.at_css("title").text, body.at_css('meta[property="og:title"]')["content"],
                body.at_css('meta[property="og:description"]')["content"]]
      expect(titles.join).not_to include("Sunday lunch", contest.join_token)
      expect(body.at_css('meta[property="og:image"]')["content"]).to include("/share/contest-en.png")
    end

    it "refuses a join once New York has opened", :aggregate_failures do
      travel_to(contest.locks_at)
      join(contest, "Late", stocks.first(5))
      expect(response).to have_http_status(:unprocessable_content)
      expect(ContestPlayer.count).to eq(0)
    end

    it "refuses a 31st player", :aggregate_failures do
      create_list(:contest_player, Contest::MAX_PLAYERS, contest: contest, asset_ids: stocks.first(5).map(&:id))
      join(contest, "One too many", stocks.first(5))
      expect(response).to have_http_status(:unprocessable_content)
      expect(contest.players.count).to eq(Contest::MAX_PLAYERS)
    end

    it "refuses a nickname already taken, whatever its case, or one of the lines that always play", :aggregate_failures do
      join(contest, "Sam", stocks.first(5))
      join(contest, "SAM", stocks.last(5))
      join(contest, "The monkey", stocks.last(5))
      expect(contest.players.pluck(:nickname)).to eq(["Sam"])
    end

    it "escapes a nickname" do
      join(contest, "<b>Bob</b>", stocks.first(5))
      get contest_board_path(token: contest.join_token)
      expect(response.body).to include("&lt;b&gt;Bob&lt;/b&gt;")
    end

    it "opens nothing with a made-up token or another kind of link", :aggregate_failures do
      get contest_board_path(token: "made-up")
      expect(response).to have_http_status(:not_found)
      get contest_board_path(token: contest.organiser_token)
      expect(response).to have_http_status(:not_found)
      expect(body.text).to include("This link opens nothing")
    end

    it "counts a join with the number of players only, once analytics are accepted" do
      allow(PosthogSettings).to receive(:key).and_return("phc_test")
      cookies[AnalyticsConsent::COOKIE] = AnalyticsConsent::ACCEPTED
      expect { join(contest, "Grandma", stocks.first(5)) }.to have_enqueued_job(FunnelEventJob).with(
        hash_including(event: "contest_joined", properties: { players: 1, "$process_person_profile": false })
      )
    end
  end

  describe "a player's own link" do
    let(:contest) { create(:contest, starts_on: Date.new(2027, 1, 4)) }
    let!(:other) { create(:contest_player, contest: contest, nickname: "Alex", asset_ids: stocks.last(5).map(&:id)) }
    let(:player) { create(:contest_player, contest: contest, nickname: "Sam", asset_ids: stocks.first(5).map(&:id)) }

    it "shows the player's five and no one else's", :aggregate_failures do
      get contest_player_path(token: player.token)
      expect(response.body).to include("PICK0")
      expect(response.body).not_to include("PICK9", "Pickable 9")
      expect(body.text).to include("Alex")
    end

    it "changes the picks until the start, and not after", :aggregate_failures do
      patch contest_player_path(token: player.token), params: { contest_player: { nickname: "Sammy", asset_ids: stocks[2..6].map(&:id) } }
      expect(player.reload).to have_attributes(nickname: "Sammy", asset_ids: stocks[2..6].map(&:id))

      travel_to(contest.locks_at)
      patch contest_player_path(token: player.token), params: { contest_player: { asset_ids: stocks.first(5).map(&:id) } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(player.reload.asset_ids).to eq(stocks[2..6].map(&:id))
    end

    it "lets the player leave, at any time", :aggregate_failures do
      travel_to(contest.locks_at + 1.day)
      delete contest_player_path(token: player.token)
      expect(ContestPlayer.exists?(player.id)).to be(false)
      expect(response).to redirect_to(contest_board_path(token: contest.join_token))
    end

    it "is no organiser's link", :aggregate_failures do
      get contest_organiser_path(token: player.token)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "the organiser's link" do
    let(:contest) { create(:contest, name: "Office", starts_on: Date.new(2027, 1, 4)) }
    let!(:player) { create(:contest_player, contest: contest, nickname: "Sam", asset_ids: stocks.first(5).map(&:id)) }
    let(:token) { contest.organiser_token }

    it "shows both links and the players, never their picks", :aggregate_failures do
      get contest_organiser_path(token: token)
      expect(body.at_css("#contest_join_link")["value"]).to eq(contest_board_url(token: contest.join_token))
      expect(body.text).to include("Sam")
      expect(response.body).not_to include("PICK0")
    end

    it "renames the contest and a player, and removes a player", :aggregate_failures do
      patch contest_organiser_path(token: token), params: { contest: { name: "Office 2027" } }
      patch contest_organiser_player_path(player, token: token), params: { contest_player: { nickname: "S." } }
      expect([contest.reload.name, player.reload.nickname]).to eq(["Office 2027", "S."])

      delete contest_organiser_player_path(player, token: token)
      expect(contest.players.count).to eq(0)
    end

    it "renames a player after the start too" do
      travel_to(contest.locks_at + 1.day)
      patch contest_organiser_player_path(player, token: token), params: { contest_player: { nickname: "Anonymous" } }
      expect(player.reload.nickname).to eq("Anonymous")
    end

    it "removes only a player of its own contest" do
      stranger = create(:contest_player, asset_ids: stocks.first(5).map(&:id))
      delete contest_organiser_player_path(stranger, token: token)
      expect(response).to have_http_status(:not_found)
    end

    it "makes a new link, and the one before opens nothing", :aggregate_failures do
      post new_link_contest_organiser_path(token: token)
      expect(response).to redirect_to(contest_organiser_path(token: contest.reload.organiser_token))
      get contest_organiser_path(token: token)
      expect(response).to have_http_status(:not_found)
    end

    it "deletes the contest and its players", :aggregate_failures do
      delete contest_organiser_path(token: token)
      expect([Contest.count, ContestPlayer.count]).to eq([0, 0])
      get contest_board_path(token: contest.join_token)
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "playing again" do
    let(:contest) { create(:contest, name: "Office", months: 1, starts_on: Date.new(2026, 12, 14)) }

    it "waits for a contest to be over", :aggregate_failures do
      create(:contest_player, contest: contest, asset_ids: stocks.first(5).map(&:id))
      post contest_replay_path(token: contest.join_token)
      expect(Contest.count).to eq(1)
      expect(response).to redirect_to(contest_board_path(token: contest.join_token))
    end

    it "starts one nobody played anew, under new links", :aggregate_failures do
      post contest_replay_path(token: contest.join_token)
      again = Contest.order(:id).last
      expect(again).to have_attributes(name: "Office", months: 1, starts_on: Date.new(2027, 1, 4))
      expect(response).to redirect_to(contest_organiser_path(token: again.organiser_token))
    end
  end

  describe "the throttle" do
    let!(:original_store) { Rack::Attack.cache.store }

    before do
      Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
      Rack::Attack.enabled = true
      Rack::Attack.reset!
    end

    after do
      Rack::Attack.reset!
      Rack::Attack.cache.store = original_store
    end

    it "refuses a 61st change in an hour from one connection, PATCH and DELETE included" do
      contest = create(:contest)
      travel_to(saturday.beginning_of_hour) do
        61.times { patch contest_organiser_path(token: contest.organiser_token), params: { contest: { name: "Office" } } }
      end
      expect(response).to have_http_status(:too_many_requests)
    end

    it "refuses a sixth contest in an hour from one connection" do
      travel_to(saturday.beginning_of_hour) { 6.times { |n| start(name: "Contest #{n}") } }
      expect(response).to have_http_status(:too_many_requests)
    end
  end
end
