# frozen_string_literal: true

require "rails_helper"

RSpec.describe "A list page past the end" do
  context "with a screener scan whose matches have shrunk" do
    let(:scan) { { indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: "1", items: 25 } }

    before do
      seed_asset_values(create(:stock, symbol: "AAA"), 20.downto(1).map { |n| n.days.ago.to_date }) { |_date, i| { close: 100 + i } }
      sign_in create(:user)
    end

    it "opens the first page of the same scan, in the same language, without using up a free one", :aggregate_failures do
      expect { get "/fr/screeners", params: scan.merge(page: 3) }.not_to change(ScreenerUsage, :count)
      expect(response).to have_http_status(:found)
      expect(response).to redirect_to("/fr/screeners?#{scan.to_query}")

      follow_redirect!
      expect(response.body).to include("AAA")
    end
  end

  context "with two lists on the page" do
    it "resets only the one that is past its end" do
      round = create(:arena_round)
      create(:arena_trade, round: round)

      get alpha_arena_agent_path(round.agent, trades_page: 2, page: 4)

      expect(response).to redirect_to(alpha_arena_agent_path(round.agent, page: 4))
    end
  end

  context "with an address that names another host" do
    it "stays on the site" do
      sign_in create(:user, :admin)

      get "/admin/users", params: { page: 9, host: "example.org", only_path: "false" }

      expect(response).to redirect_to("http://www.example.com/admin/users?host=example.org&only_path=false")
    end
  end
end
