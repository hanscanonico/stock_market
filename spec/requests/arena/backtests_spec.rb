# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Backtests" do
  let(:user) { create(:user) }

  def example_links(param) = response.parsed_body.css("#test_examples a[href*='#{param}=']")
  def traded = response.parsed_body.at_css("#config_category option[selected]")["value"]

  describe "GET /alpha-arena/backtests/new" do
    it "lets a guest write a strategy, in either language and from a search engine" do
      ["/alpha-arena/backtests/new", "/fr/alpha-arena/backtests/new"].each do |path|
        get path, params: { template: "breakout" }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.at_css("link[rel=canonical]")["href"]).to end_with(path)
        expect(response.body).not_to include('content="noindex')
      end
    end

    it "renders the form for a signed-in user, free plan included" do
      sign_in user
      get new_arena_backtest_path

      expect(response).to have_http_status(:ok)
    end

    it "leads a visitor back to the tested strategies, and a member to their own tests", :aggregate_failures do
      get new_arena_backtest_path
      expect(response.parsed_body.at_css(".back-link")["href"]).to eq("/alpha-arena/examples")

      sign_in user
      get new_arena_backtest_path
      expect(response.parsed_body.at_css(".back-link")["href"]).to eq("/alpha-arena/backtests")
    end

    it "still renders for rules no form would send" do
      sign_in create(:user)
      rule = { indicator_kind: "rsi", period: "14", comparator: "is_below", threshold: "NaN" }
      odd = [{ buy: { "0" => rule } }, { buy: rule }, { buy: [{ indicator_kind: "price", threshold: "1e400" }], sell: "rsi" },
             { buy: { "0" => rule }, stop_loss: "1e400", take_profit: "ten", trailing_stop: "-" }]

      odd.each do |config|
        get new_arena_backtest_path(strategy_key: "custom_rules", config: config)

        expect(response).to have_http_status(:ok)
      end
    end

    it "keeps the assets chosen from one example to the next", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "golden_cross")
      create(:stock, symbol: "NVDA", name: "Nvidia", asset_values_count: 2)

      get new_arena_backtest_path(template: "golden_cross", config: { symbols: ["NVDA"] })

      form = response.parsed_body
      expect(form.css("select[name='config[symbols][]'] option[selected]").pluck("value")).to eq(["NVDA"])
      expect(example_links("template").size).to eq(Arena::RuleTemplate.all.size)
      expect(example_links("template").pluck("href")).to all(include("#{CGI.escape('config[symbols][]')}=NVDA"))
      expect(form.css("#test_examples a[href*='backtests/new']").pluck("rel")).to all(eq("nofollow"))
      expect(main_text).to include("Own Nvidia only while the 50-day average price is above the 200-day average.")
      expect(main_text).not_to include("See the full result")
    end

    context "with nothing asked for" do
      before { create(:stock, symbol: "AAPL", name: "Apple Inc.", asset_values_count: 2) }

      it "opens on the home page's first test, beside what it gave", :aggregate_failures do
        create(:arena_backtest, :example, example_key: "dip_in_uptrend", example_symbol: "AAPL")
        get new_arena_backtest_path

        expect(traded).to eq("chosen")
        expect(main_text).to include("Buy Apple after a sharp drop in a long rise. Sell once the price has bounced back. " \
                                     "$100,000 became $112,000 from Mar 3, 2025 to Apr 30, 2025. Holding Apple gave $105,000. See the full result")
        expect(response.parsed_body.css("#test_examples a").pluck("href")).to include(arena_example_path("dip-in-uptrend", "aapl"))
      end

      it "opens on the same rules over their own list while that test has no result", :aggregate_failures do
        get new_arena_backtest_path

        expect(traded).to eq("stock")
        expect(main_text).to include("Buys stocks in a long-term uptrend that have just been sold off")
      end
    end

    it "opens on rules for a strategy it doesn't know, or that has no past to test", :aggregate_failures do
      %w[bogus assistant_picks].each do |key|
        get new_arena_backtest_path(strategy_key: key)

        expect(response.parsed_body.at_css("h1").text).to eq("Test your own rules")
        expect(response.parsed_body.at_css("input[name=strategy_key]")["value"]).to eq("custom_rules")
      end
    end

    it "shows what an example gave on any stock of the weekly tests, which has no page of its own", :aggregate_failures do
      create(:stock, symbol: "KO", asset_values_count: 2)
      create(:arena_stock_result, example_key: "golden_cross", example_symbol: "KO")
      get new_arena_backtest_path(template: "golden_cross", config: { symbols: ["KO"] })

      expect(main_text).to include("$100,000 became $150,000 from Dec 21, 2016 to Dec 21, 2026. Holding KO gave $200,000.")
      expect(main_text).not_to include("See the full result")
    end

    it "shows an example's result on its own list alone, and keeps another list for the next example", :aggregate_failures do
      create(:arena_backtest, :example, example_key: "golden_cross")
      get new_arena_backtest_path(template: "golden_cross")
      expect(main_text).to include("Owns stocks only while their 50-day average", "$100,000 became $112,000")
      expect(example_links("template").pluck("href").join).not_to include("category")

      { "crypto" => "crypto", "" => "", "stock" => nil }.each do |list, kept|
        get new_arena_backtest_path(template: "golden_cross", config: { category: list })

        expect(traded).to eq(list)
        expect(main_text.include?("$100,000 became")).to be(kept.nil?)
        expect(main_text.include?("Own an asset only while the 50-day average")).to be(!kept.nil?)
        expect(example_links("template").first["href"][/category%5D=\w*/]).to eq(("category%5D=#{kept}" if kept))
      end
    end

    context "with the rules of an example written in the form" do
      let(:rules) { Arena::RuleTemplate.find("golden_cross").config }

      before { create(:arena_backtest, :example, example_key: "golden_cross") }

      def ask(changes = {})
        get new_arena_backtest_path(strategy_key: "custom_rules", config: rules.merge(changes)),
            headers: { "Turbo-Frame" => "test_examples" }
        [response.parsed_body.at_css("[aria-current]")&.text, response.parsed_body.at_css("[data-announcer-target=news]").text.squish]
      end

      it "gives what it did, alone in its frame", :aggregate_failures do
        expect(ask).to match(["Golden cross", start_with("Owns stocks only while their 50-day average").and(include("$100,000 became $112,000"))])
        expect(response.parsed_body.css("h1, form")).to be_empty
      end

      it "says how it sells once a limit replaces the exit of the example", :aggregate_failures do
        buys = "Buys when its 50-day average is above its 200-day average. "

        expect(ask("take_profit" => "20").last).to include("#{buys}Sells at the first close 20% or more above the price paid.")
        expect(ask("trailing_stop" => "10").last).to include("#{buys}Sells at the first close 10% or more below its peak")
      end

      it "keeps the sentence of the example beside a limit that can't be tested" do
        expect(ask("take_profit" => "a lot").last).to start_with("Owns stocks only while their 50-day average")
      end

      it "has no result for other limits or holdings" do
        [{ "stop_loss" => "10" }, { "top_n" => "9" }, { "rank_by" => "weakest" }].each do |change|
          expect(ask(change)).to match(["Golden cross", end_with("200-day average. No result yet: run the test to see it.")]), change.to_s
        end
      end

      it "is no example any more once a rule changes, and keeps the list for the next one", :aggregate_failures do
        faster = rules.fetch("buy").sole.merge("period" => "20")

        expect(ask("buy" => [faster], "category" => "crypto")).to eq([nil, "No result yet: run the test to see it."])
        expect(example_links("template").pluck("href")).to all(include("#{CGI.escape('config[category]')}=crypto"))
      end
    end

    it "offers the home page's ideas first, then the example in the form wherever it stands", :aggregate_failures do
      ideas = ["Buy the dip", "Golden cross", "200-day average", "RSI 30 to 70"]
      { "golden_cross" => ideas, "supertrend" => [*ideas, "Supertrend"] }.each do |key, names|
        get new_arena_backtest_path(template: key)

        pills = response.parsed_body.css("#test_examples .category-pill")
        expect(pills.map(&:text)).to eq(names)
        expect(pills.select { |pill| pill["aria-current"] }.map(&:text)).to eq([Arena::RuleTemplate.find(key).name])
        expect(response.parsed_body.css("#test_examples details a").map(&:text)).not_to include(*names)
      end
    end

    it "says what each kind of strategy is, in both languages", :aggregate_failures do
      kinds = { "fixed_mix" => ["Test a mix of your own", "Your mix", "60/40 portfolio"],
                "rotation" => ["Test a rotation of your own", "Your rotation", nil],
                "random_monkey" => ["Test “Random Monkey”", "Its settings", "Random Monkey"] }
      kinds.each do |key, (title, heading, example)|
        get new_arena_backtest_path(strategy_key: key)

        expect(response.parsed_body.at_css("h1").text).to eq(title)
        expect(response.parsed_body.at_css(".arena-strategy-group h2").text).to eq(heading)
        expect(response.parsed_body.at_css("#test_examples [aria-current]")&.text).to eq(example)
        expect(example_links("template").pluck("href").join).not_to include("config")
      end

      get "/fr/alpha-arena/backtests/new", params: { strategy_key: "custom_rules" }
      expect(main_text).to include("Tester vos propres règles", "Partir d'un exemple", "Vos règles", "Sur quels actifs")
    end

    it "folds the trading costs and the rounds away, unless they are not the usual ones", :aggregate_failures do
      opened = lambda do |asked|
        get new_arena_backtest_path(asked)
        response.parsed_body.at_css("details:has([name=horizon])").key?("open")
      end

      expect(opened.call({})).to be(false)
      expect(opened.call(horizon: "week")).to be(true)
      expect(opened.call(frictionless: "1")).to be(true)
    end

    it "falls back to no rounds for a round length the list does not hold" do
      get new_arena_backtest_path(horizon: "fortnight")

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("select[name='horizon'] option[selected]")["value"]).to eq("continuous")
    end
  end

  describe "POST /alpha-arena/backtests" do
    let(:dates) { (Date.new(2024, 3, 1)..Date.new(2025, 4, 30)).select(&:on_weekday?) }
    let(:written) do
      { strategy_key: "custom_rules", horizon: "continuous", starts_on: "2025-03-03",
        config: { top_n: "4", category: "crypto", buy: { "0" => { indicator_kind: "rsi", period: "14", output: "value",
                                                                  comparator: "is_below", threshold: "31" } } } }
    end

    before { create_list(:crypto, 4).each { |asset| seed_asset_values(asset, dates) } }

    it "asks a guest to sign up, and brings their strategy back once they are in" do
      expect { post arena_backtests_path, params: written }.not_to change(Arena::Backtest, :count)
      expect(response).to redirect_to(new_user_registration_path)

      post user_session_path, params: { user: { email: user.email, password: user.password } }
      follow_redirect!

      expect(request.path).to eq(new_arena_backtest_path)
      expect(response.parsed_body.at_css("input[name='config[buy][0][threshold]']")["value"]).to eq("31")
    end

    it "tells a guest what to fix before asking them to sign up, with a start date that works" do
      post arena_backtests_path, params: written.merge(starts_on: "2020-01-02")

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Start date is too early")
      fixed = response.parsed_body.at_css("#starts_on")["value"]
      post arena_backtests_path, params: written.merge(starts_on: fixed)
      expect(response).to redirect_to(new_user_registration_path)
    end

    it "asks for an asset, or a whole list, if none is chosen", :aggregate_failures do
      post arena_backtests_path, params: written.deep_merge(config: { category: "chosen" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css("[role=alert]").text.squish).to include("Choose at least one asset, or a whole list.")
      expect(traded).to eq("chosen")
    end

    it "refuses a strategy it doesn't know, or none, without an error page" do
      [{}, { strategy_key: "bogus" }].each do |params|
        post arena_backtests_path, params: params

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "with a round length the list does not hold, signed out" do
      def errors_shown = response.parsed_body.css("[role=alert] p").map(&:text)

      it "re-renders the form with one error and the strategy kept" do
        post arena_backtests_path, params: written.merge(horizon: "fortnight")

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors_shown).to eq(["Round length is not one of the choices on offer"])
        expect(response.parsed_body.at_css("input[name='config[buy][0][threshold]']")["value"]).to eq("31")
        expect(response.parsed_body.at_css("#starts_on")["value"]).to eq("2025-03-03")
      end

      it "names the error in French" do
        post "/fr/alpha-arena/backtests", params: written.merge(horizon: "fortnight")

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors_shown).to eq(["Durée des manches ne fait pas partie des choix proposés"])
      end
    end

    ["text/vnd.turbo-stream.html", "application/json"].each do |accept|
      it "answers a failed run with the form to a request accepting only #{accept}" do
        post arena_backtests_path, params: written.merge(starts_on: "2020-01-02"), headers: { "Accept" => accept }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.media_type).to eq("text/html")
        expect(response.parsed_body.at_css("form[action='#{arena_backtests_path}']")).to be_present
      end
    end

    it "keeps a guest's language, whatever their browser prefers" do
      get "/fr/alpha-arena/backtests/new"
      action = response.parsed_body.at_css("form[action$='/backtests']")["action"]
      post action, params: written, headers: { "Accept-Language" => "en" }
      expect(flash[:notice]).to eq(I18n.t("gates.arena_backtest_signup", locale: :fr))

      post user_session_path, params: { user: { email: user.email, password: user.password } }
      expect(response.location).to include("/fr/alpha-arena/backtests/new?")
    end

    it "remembers the test it was changed from, through signing up too", :aggregate_failures do
      origin = create(:arena_backtest, :succeeded)
      post arena_backtests_path, params: written.merge(from: origin.token)
      expect(session["user_return_to"]).to include("from=#{origin.token}")

      sign_in user
      post arena_backtests_path, params: written.merge(from: origin.token)
      expect(user.arena_backtests.last.origin).to eq(origin)
    end

    it "doesn't offer the picks of an assistant, which has no past to test", :aggregate_failures do
      get new_arena_backtest_path

      expect(example_links("strategy_key").pluck("href")).to include(end_with("strategy_key=momentum_5d"))
      expect(example_links("strategy_key").pluck("href").join).not_to include("assistant_picks")
    end

    it "keeps what was just written over the test it started from, once refused", :aggregate_failures do
      origin = create(:arena_backtest, :succeeded, horizon: "week")
      sign_in user
      post arena_backtests_path, params: written.merge(from: origin.token, starts_on: "2025-04-25")

      expect(response).to have_http_status(:unprocessable_content)
      form = response.parsed_body.at_css("form[action='#{arena_backtests_path}']")
      expect(form.at_css("input[name=strategy_key]")["value"]).to eq("custom_rules")
      expect(form.at_css("input[name=from]")["value"]).to eq(origin.token)
    end

    it "compares an earlier run asked for again with the test just started from" do
      sign_in user
      post arena_backtests_path, params: written
      earlier = user.arena_backtests.sole.tap { |run| run.update!(status: "succeeded") }
      origin = create(:arena_backtest, :succeeded, user: user)
      [origin, earlier].each { |start| post arena_backtests_path, params: written.merge(from: start.token) }

      expect(response).to redirect_to(arena_backtest_path(earlier))
      expect(earlier.reload.origin).to eq(origin)
    end

    it "keeps a guest's chosen assets through signing up" do
      symbols = Asset.by_type("crypto").limit(2).pluck(:symbol).sort
      post arena_backtests_path, params: written.deep_merge(config: { symbols: symbols, top_n: "2" })
      post user_session_path, params: { user: { email: user.email, password: user.password } }
      follow_redirect!

      expect(response.parsed_body.css("select[name='config[symbols][]'] option[selected]").pluck("value"))
        .to match_array(symbols)
    end

    it "says so for chosen assets without enough history" do
      young = create(:stock, symbol: "YOUNG")
      seed_asset_values(young, dates.last(5))
      post arena_backtests_path, params: written.deep_merge(config: { symbols: ["YOUNG"] })

      expect(response.body).to include("The assets you chose don&#39;t have enough price history for these settings. Try shorter periods")
    end

    context "with the form as a browser sends it" do
      before do
        [*create_list(:stock, 10), *create_list(:etf, 5)].each { |asset| seed_asset_values(asset, dates) }
      end

      def submitted(form)
        fields = form.css("input[name], select[name]").reject do |field|
          field["type"] == "checkbox" || field.ancestors("fieldset[disabled]").any?
        end
        fields.to_h do |field|
          chosen = field.css("option[selected]").first || field.css("option").first
          [field["name"], field.name == "select" ? chosen&.[]("value").to_s : field["value"].to_s]
        end
      end

      Arena::RuleTemplate.all.map(&:key).each do |key|
        it "keeps the #{key} example through signing up" do
          get new_arena_backtest_path(template: key)
          sent = submitted(response.parsed_body.at_css("form[action='#{arena_backtests_path}']"))
          post arena_backtests_path, params: Rack::Utils.parse_nested_query(Rack::Utils.build_query(sent))
          expect(flash[:notice]).to eq(I18n.t("gates.arena_backtest_signup"))

          post user_session_path, params: { user: { email: user.email, password: user.password } }
          follow_redirect!

          expect(submitted(response.parsed_body.at_css("form[action='#{arena_backtests_path}']"))).to eq(sent)
        end
      end

      it "doesn't promise to keep a strategy too long for the session" do
        rule = { indicator_kind: "bollinger_bands", period: "20", output: "middle", comparator: "crosses_above",
                 compare_kind: "bollinger_bands", compare_period: "20", compare_output: "upper" }
        rows = Array.new(3) { |index| [index.to_s, rule] }.to_h
        post arena_backtests_path, params: written.merge(config: { top_n: "4", buy: rows, sell: rows.first(2).to_h })

        expect(response).to redirect_to(new_user_registration_path)
        expect(flash[:notice]).to eq(I18n.t("gates.arena_backtest_signup_only"))
      end
    end

    it "offers more runs a day to a free user who used theirs up" do
      seed_asset_values(create(:stock), (Date.new(2023, 1, 2)..Date.new(2025, 4, 30)).select(&:on_weekday?))
      create_list(:arena_backtest, Entitlement::FREE_DAILY_BACKTESTS, :succeeded, user: user)
      sign_in user
      post arena_backtests_path, params: written.deep_merge(config: { top_n: "1", category: "stock" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css(".gate-notice a")["href"]).to eq(new_subscription_path)
    end
  end

  describe "GET /alpha-arena/backtests/:token" do
    let(:user) { create(:user, :pro) }
    let(:backtest) { create(:arena_backtest, :succeeded, user: user) }

    it "shows the run to anyone holding the link, unindexed, and leads them to the tested strategies", :aggregate_failures do
      get arena_backtest_path(backtest)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('name="robots" content="noindex')
      expect(response.parsed_body.at_css(".back-link")["href"]).to eq("/alpha-arena/examples")
    end

    context "with rounds" do
      let(:backtest) { create(:arena_backtest, :succeeded, starts_on: Date.new(2025, 3, 5), rounds_count: 2) }

      def results(settled:, language: "en")
        %w[2025-03-05 2025-03-10 2025-03-17 2025-03-24].each.with_index(1) do |day, position|
          backtest.rounds.create!(position: position, started_on: day, ends_on: Date.iso8601(day).end_of_week, final_value: 101_000,
                                  status: position <= settled ? "settled" : "open", starting_cash: 100_000, return_pct: 1,
                                  fees_paid: 0, trades_count: 0, trades: [])
        end
        get arena_backtest_path(backtest), headers: { "Accept-Language" => language }
        page = response.parsed_body
        [page.css(".arena-stat").map { |stat| stat.text.squish }, page.css("#rounds tbody tr").map { |row| row.css("td")[1].text.squish }]
      end

      it "names full rounds and marks the first one, once left out of the figures", :aggregate_failures do
        figures, rows = results(settled: 3)

        expect(figures).to include("Full rounds 2")
        expect(rows.map { |row| row.end_with?("Not a full round") }).to eq([true, false, false, false])
      end

      it "says so in French" do
        figures, rows = results(settled: 3, language: "fr")

        expect(figures).to include("Manches complètes 2")
        expect(rows.first).to end_with("Manche incomplète")
      end

      it "names settled rounds and marks none with every one of them in the figures", :aggregate_failures do
        figures, rows = results(settled: 2)

        expect(figures).to include("Settled rounds 2")
        expect(rows.join).not_to include("full round")
      end
    end

    it "gives a shared link's preview the result, once there is one", :aggregate_failures do
      description = -> { response.parsed_body.at("meta[property='og:description']")["content"] }

      get arena_backtest_path(backtest)
      expect(description.call).to eq("$100,000 became $112,000 from Mar 3, 2025 to Mar 28, 2025. " \
                                     "A hypothetical backtest on real past prices.")
      expect(response.parsed_body.at("[data-controller=share]")).to be_present

      get arena_backtest_path(create(:arena_backtest, user: user))
      expect(description.call).to start_with("Write buy and sell rules without code, test them on one stock or a whole market")
      expect(response.parsed_body.at("[data-controller=share]")).to be_nil
    end

    it "offers entering the Arena to its owner only" do
      get arena_backtest_path(backtest)
      expect(response.body).not_to include(I18n.t("arena.backtests.show.enter_arena"))

      sign_in user
      get arena_backtest_path(backtest)
      expect(response.body).to include(I18n.t("arena.backtests.show.enter_arena"))
    end

    it "sends an owner who can't run another agent to the pricing page" do
      free = create(:user)
      create(:arena_agent, :private_agent, user: free)
      sign_in free
      get arena_backtest_path(create(:arena_backtest, :succeeded, user: free))

      link = response.parsed_body.css("a").find { |a| a.text.include?(I18n.t("arena.backtests.show.enter_arena")) }
      expect(link["href"]).to eq(new_subscription_path)
    end

    it "invites anyone else to test their own strategy" do
      get arena_backtest_path(backtest)

      expect(response.parsed_body.at_css(".arena-offer a.btn")["href"]).to eq(new_arena_backtest_path)
    end

    context "with the owner's own rules" do
      let(:config) do
        rules = Arena::RuleTemplate.find("dip_in_uptrend").config
        Arena::StrategyRegistry.config_for("custom_rules", rules.merge("stop_loss" => 7.5, "take_profit" => 20))
      end
      let(:backtest) do
        create(:arena_backtest, :succeeded, user: user, strategy_key: "custom_rules", horizon: "continuous", config: config,
                                            starts_on: Date.new(2025, 1, 2), through_latest: true)
      end

      before { sign_in user }

      # The config a browser would send: disabled fieldsets are left out, selects send their chosen option or the first.
      def submitted_config(form)
        fields = form.css("input, select").reject { |field| field.ancestors("fieldset[disabled]").any? }
        pairs = fields.map { |field| [field["name"], field["value"] || (field.at_css("option[selected]") || field.at_css("option"))&.[]("value")] }
        query = pairs.filter_map { |name, value| "#{CGI.escape(name)}=#{CGI.escape(value.to_s)}" if name }.join("&")
        Arena::StrategyRegistry.config_for("custom_rules", Rack::Utils.parse_nested_query(query)["config"])
      end

      it "carries every rule into the form for a live agent" do
        get arena_backtest_path(backtest)
        get response.parsed_body.at_css("a[href^='#{new_arena_agent_path}?']")["href"]

        expect(submitted_config(response.parsed_body.at_css("form[action='#{arena_agents_path}']"))).to eq(config)
      end

      it "says how many assets it can hold, unless it trades a single one", :aggregate_failures do
        get arena_backtest_path(backtest)
        expect(main_text).to include("Maximum holdings: 5")

        backtest.update!(config: config.except("category").merge("symbols" => ["KO"]))
        get arena_backtest_path(backtest)
        expect(main_text).to include("Can trade: KO")
        expect(main_text).not_to include("Maximum holdings")
      end

      it "says that the alerts it offers leave the limits out", :aggregate_failures do
        create(:stock, symbol: "S1")
        rules = Arena::RuleTemplate.find("rsi_30_70").config.merge("symbols" => ["S1"])
        { rules => be(false), rules.merge("stop_loss" => 10) => be(true) }.each do |fields, shown|
          backtest.update!(config: Arena::StrategyRegistry.config_for("custom_rules", fields))
          get arena_backtest_path(backtest)

          expect(response.body).to include("Get an email when it happens")
          expect(response.body.include?("No alert covers these limits")).to shown
        end
      end

      it "offers the alerts on the instrument its rules read, but none on a price level", :aggregate_failures do
        vix = create(:asset, symbol: "^VIX", name: "CBOE Volatility Index", assetable: build(:assets_index), asset_values_count: 2)
        create(:etf, symbol: "SPY", asset_values_count: 2)
        on_vix = ->(buy) { Arena::StrategyRegistry.config_for("custom_rules", { "symbols" => ["SPY"], "buy" => [buy.merge("watch" => "^VIX")] }) }

        backtest.update!(config: on_vix.call("indicator_kind" => "rsi", "period" => 14, "output" => "value", "comparator" => "is_below", "threshold" => 30))
        get arena_backtest_path(backtest)
        links = response.parsed_body.css(".arena-alert-links a")
        expect(links.map { |link| link.text.squish }).to eq(["The VIX has its 14-day RSI crossing below 30", "The VIX has its 14-day RSI crossing above 30"])
        expect(links.map { |link| Rack::Utils.parse_query(URI(link["href"]).query)["asset_id"] }.uniq).to eq([vix.id.to_s])

        backtest.update!(config: on_vix.call("indicator_kind" => "price", "comparator" => "is_above", "threshold" => 30))
        get arena_backtest_path(backtest)
        expect(response.parsed_body.css(".arena-alert-links a").map { |link| link.text.squish }).to eq([])
      end

      it "says that an instrument its rules read is no longer quoted" do
        create(:asset, symbol: "^GONE", assetable: build(:assets_index), asset_values_count: 2, current_price_date: 1.year.ago)
        rule = { "indicator_kind" => "price", "comparator" => "is_above", "threshold" => 30, "watch" => "^GONE" }
        backtest.update!(config: Arena::StrategyRegistry.config_for("custom_rules", { "symbols" => ["KO"], "buy" => [rule] }))
        get arena_backtest_path(backtest)

        expect(main_text).to include("Buys when ^GONE is above 30", "^GONE is no longer quoted here, so the rules that read it are never met")
      end

      it "sends every rule again to run it over newer prices" do
        seed_asset_values(create(:stock), [Date.new(2025, 3, 31), Date.new(2025, 4, 1)])
        get arena_backtest_path(backtest)

        expect(submitted_config(response.parsed_body.at_css("form[action='#{arena_backtests_path}']"))).to eq(config)
      end
    end

    context "with a test changed from another" do
      def rules(**changes)
        fields = Arena::RuleTemplate.find("dip_in_uptrend").config.merge(changes.stringify_keys)
        Arena::StrategyRegistry.config_for("custom_rules", fields)
      end

      def finished_test(**attributes)
        create(:arena_backtest, :succeeded, user: user, strategy_key: "custom_rules", horizon: "continuous", config: rules,
                                            ends_on: Date.new(2025, 4, 30),
                                            equity: [["2025-03-03", 100_000.0], ["2025-03-28", 112_000.0]], **attributes)
      end

      def table = response.parsed_body.css("#comparison tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }

      let(:origin) { finished_test }
      let(:backtest) do
        finished_test(origin: origin, config: rules(stop_loss: 10),
                      equity: [["2025-03-03", 100_000.0], ["2025-03-27", 80_000.0], ["2025-03-28", 90_000.0], ["2025-04-30", 95_000.0]])
      end

      it "shows its owner what changed and what that did, up to the last day of both", :aggregate_failures do
        sign_in user
        get arena_backtest_path(backtest)

        expect(response.body).to include("By March 28, 2025, this test had $22,000 less than the one you started from.")
          .and include("The table stops on that day")
        expect(table).to eq([["", "Before", "This test"],
                             ["Settings", "—", "Sells at the first close 10% or more below the price paid"],
                             ["Dates", "Mar 3 to Mar 28, 2025", "Mar 3 to Apr 30, 2025"],
                             ["$100,000 became", "$112,000", "$90,000"],
                             ["Worst drop from a high", "0.00%", "-20.00%"]])
      end

      it "keeps the other test from anyone else" do
        get arena_backtest_path(backtest)

        expect(response.body).not_to include(arena_backtest_path(origin))
      end

      it "doesn't compare amounts between different start days" do
        origin.update!(starts_on: Date.new(2025, 2, 3), equity: [["2025-02-03", 100_000.0], ["2025-03-28", 112_000.0]])
        sign_in user
        get arena_backtest_path(backtest)

        expect(response.body).to include("The two tests cover different dates")
        expect(table).to include(["Dates", "Feb 3 to Mar 28, 2025", "Mar 3 to Apr 30, 2025"])
      end

      it "points to the returns per year between long tests that began on different days" do
        years = ->(from) { { starts_on: Date.new(from, 1, 3), equity: [["#{from}-01-03", 100_000.0], ["2025-04-30", 150_000.0]] } }
        origin.update!(years.call(2022))
        backtest.update!(years.call(2023))
        sign_in user
        get arena_backtest_path(backtest)

        expect(response.body).to include("compare the returns per year rather than the amounts")
        expect(table.map(&:first)).to include("Per year")
      end

      it "names the rounds and the fees that changed, and no dates over the same days", :aggregate_failures do
        backtest.update!(horizon: "month", config: rules.merge("frictionless" => true), equity: origin.equity)
        sign_in user
        get arena_backtest_path(backtest)

        expect(response.body).to include("both tests had the same amount")
        expect(response.body).not_to include("The table stops on that day")
        expect(table[1]).to eq(["Settings", "Rounds: No resetTrading costs paid", "Rounds: 1 monthNo trading costs"])
        expect(table.map(&:first)).not_to include("Dates")
      end

      it "compares nothing with a test that has no result, or is gone", :aggregate_failures do
        [{ status: "failed" }, { status: "succeeded", equity: [["2025-04-30", 100_000.0]] }].each do |state|
          origin.update!(state)
          sign_in user
          get arena_backtest_path(backtest)
          expect(response).to have_http_status(:ok)
          expect(table).to be_empty
        end

        origin.destroy!
        get arena_backtest_path(backtest)
        expect(response).to have_http_status(:ok)
      end
    end

    it "offers no change while the test is running" do
      get arena_backtest_path(create(:arena_backtest, status: "running"))

      expect(response.parsed_body.css("a[href*='from=']")).to be_empty
    end

    it "opens the form up to the newest prices for a test that ran to them, without fees if it had none", :aggregate_failures do
      seed_asset_values(create(:stock), [Date.new(2025, 1, 2), Date.new(2025, 4, 30)])
      backtest.update!(through_latest: true, config: backtest.config.merge("frictionless" => true))
      get new_arena_backtest_path(from: backtest.token)

      expect(response.parsed_body.at_css("input[name=ends_on]")["value"]).to eq("2025-04-30")
      expect(response.parsed_body.at_css("input[name=frictionless]")["checked"]).to be_present
      expect(response.parsed_body.at_css("#test_examples, form[data-controller]")).to be_nil
    end

    it "names the chosen assets that can't be traded any more" do
      create(:stock, symbol: "AAPL", asset_values_count: 2)
      rules = Arena::RuleTemplate.find("golden_cross").config.merge("symbols" => %w[AAPL GONE])
      backtest.update!(strategy_key: "custom_rules", config: Arena::StrategyRegistry.config_for("custom_rules", rules))
      get new_arena_backtest_path(from: backtest.token)

      expect(response.body).to include("No longer traded, so left out: GONE.")
    end

    it "opens the form filled in with the test's settings and dates, for anyone", :aggregate_failures do
      seed_asset_values(create(:stock), [Date.new(2025, 1, 2), Date.new(2025, 4, 30)])
      get arena_backtest_path(backtest)
      get response.parsed_body.at_css("a[href*='backtests/new?from=']")["href"]

      form = response.parsed_body.at_css("form[action='#{arena_backtests_path}']")
      expect(form.at_css("input[name=from]")["value"]).to eq(backtest.token)
      expect(form.at_css("input[name=strategy_key]")["value"]).to eq("momentum_5d")
      expect(form.at_css("#config_momentum_5d_top_n")["value"]).to eq("2")
      expect(form.at_css("select[name=horizon] option[selected]")["value"]).to eq("week")
      expect(%w[starts_on ends_on].map { |name| form.at_css("input[name=#{name}]")["value"] }).to eq(%w[2025-03-03 2025-03-28])
    end

    it "answers 404 for an unknown token" do
      get arena_backtest_path("not-a-token")

      expect(response).to have_http_status(:not_found)
    end
  end
end
