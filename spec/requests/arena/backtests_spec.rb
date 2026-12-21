# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena::Backtests" do
  let(:user) { create(:user) }

  describe "GET /alpha-arena/backtests/new" do
    it "redirects a guest to sign in" do
      get new_arena_backtest_path

      expect(response).to redirect_to(new_user_session_path)
    end

    it "renders the form for a signed-in user, free plan included" do
      sign_in user
      get new_arena_backtest_path

      expect(response).to have_http_status(:ok)
    end

    it "still renders for rules no form would send" do
      sign_in create(:user)
      rule = { indicator_kind: "rsi", period: "14", comparator: "is_below", threshold: "NaN" }
      odd = [{ buy: { "0" => rule } }, { buy: rule }, { buy: [{ indicator_kind: "price", threshold: "1e400" }], sell: "rsi" }]

      odd.each do |config|
        get new_arena_backtest_path(strategy_key: "custom_rules", config: config)

        expect(response).to have_http_status(:ok)
      end
    end
  end

  describe "GET /alpha-arena/backtests/:token" do
    let(:user) { create(:user, :pro) }
    let(:backtest) { create(:arena_backtest, :succeeded, user: user) }

    it "shows the run to anyone holding the link, unindexed" do
      get arena_backtest_path(backtest)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('name="robots" content="noindex')
    end

    it "offers entering the Arena to its owner only" do
      get arena_backtest_path(backtest)
      expect(response.body).not_to include(I18n.t("arena.backtests.show.enter_arena"))

      sign_in user
      get arena_backtest_path(backtest)
      expect(response.body).to include(I18n.t("arena.backtests.show.enter_arena"))
    end

    context "with the owner's own rules" do
      let(:config) do
        Arena::StrategyRegistry.config_for("custom_rules", Arena::RuleTemplate.find("dip_in_uptrend").config)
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

      it "sends every rule again to run it over newer prices" do
        seed_asset_values(create(:stock), [Date.new(2025, 3, 31), Date.new(2025, 4, 1)])
        get arena_backtest_path(backtest)

        expect(submitted_config(response.parsed_body.at_css("form[action='#{arena_backtests_path}']"))).to eq(config)
      end
    end

    it "answers 404 for an unknown token" do
      get arena_backtest_path("not-a-token")

      expect(response).to have_http_status(:not_found)
    end
  end
end
