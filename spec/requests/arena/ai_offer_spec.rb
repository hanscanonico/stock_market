# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The offer to readers of what Claude did" do
  before do
    round = create(:arena_round, agent: create(:arena_agent, strategy_key: "claude_opus"))
    create(:arena_snapshot, round: round)
    create(:arena_position, round: round)
  end

  %i[arena_claude_path arena_stock_picks_path].each do |page|
    it "leads from #{page}, past the sign-in, to an agent that the reader's own AI picks for", :aggregate_failures do
      user = create(:user)
      get public_send(page)
      get response.parsed_body.at_css(".arena-offer .btn")["href"]
      expect(response).to redirect_to(new_user_session_path)

      post user_session_path, params: { user: { email: user.email, password: user.password } }
      follow_redirect!
      expect(response.parsed_body.at_css("#strategy_key option[selected]").text).to eq("AI assistant's picks")
    end
  end
end
