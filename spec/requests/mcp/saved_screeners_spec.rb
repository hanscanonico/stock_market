# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Saved screeners through MCP" do
  let(:user) { create(:user) }
  let(:token) { token_of(user) }
  let(:oversold) { { name: "Oversold stocks", indicator: "rsi", comparator: "is_below", threshold: 30, category: "stock" } }

  def ask(tool, **) = answer_to(tool, token: token, **)
  def main_text = response.parsed_body.at_css("main").text.squish

  it "saves one, which the site then shows", :aggregate_failures do
    expect(ask("create_saved_screener", **oversold))
      .to include("saved_screener" => "created", "name" => "Oversold stocks", "finds" => "RSI (14) is below 30", "among" => "stock",
                  "emails_new_matches" => false, "page" => "http://www.example.com/saved_screeners")

    sign_in user
    get saved_screeners_path
    expect(main_text).to include("Oversold stocks", "RSI (14) is below 30")
  end

  it "emails a Pro user the new matches, as on the site" do
    user.update!(plan: "pro")

    expect(ask("create_saved_screener", **oversold)["emails_new_matches"]).to be(true)
  end

  it "lists those of the user alone, with the matches of the last daily run", :aggregate_failures do
    create(:saved_screener)
    create(:saved_screener, user: user, name: "Mine", last_match_count: 12, last_run_at: Time.utc(2026, 12, 23, 6, 45))
    list = ask("list_saved_screeners")

    expect(list).to include("total" => 1, "limit" => 1)
    expect(list["saved_screeners"].sole).to include("name" => "Mine", "matches_found" => 12, "as_of" => "2026-12-23T06:45:00Z", "status" => "active")
  end

  it "refuses a second one on the free plan, naming the limit, and creates nothing", :aggregate_failures do
    create(:saved_screener, user: user)
    refused = nil

    expect { refused = call_tool("create_saved_screener", token: token, **oversold) }.not_to change(SavedScreener, :count)
    expect(refused["isError"]).to be(true)
    expect(refused["content"].sole["text"])
      .to eq("Nothing was saved: the free plan has 1 saved screener, and it is in use. Delete it at http://www.example.com/saved_screeners. " \
             "Pro has more: http://www.example.com/pricing")
  end

  it "stops a Pro user at the most an account can have, without a word about Pro", :aggregate_failures do
    stub_const("Entitlement::MOST_SAVED_SCREENERS", 2)
    user.update!(plan: "pro")
    create_list(:saved_screener, 2, user: user)
    refused = call_tool("create_saved_screener", token: token, **oversold)

    expect(refused["isError"]).to be(true)
    expect(refused["content"].sole["text"]).to start_with("Nothing was saved: ").and(satisfy { |text| text.exclude?("Pro") })
    expect(SavedScreener.count).to eq(2)
  end

  it "says what is missing", :aggregate_failures do
    refused = call_tool("create_saved_screener", token: token, **oversold, name: " ")

    expect(refused["isError"]).to be(true)
    expect(refused["content"].sole["text"]).to start_with("Nothing was saved: Name")
    expect(SavedScreener.count).to eq(0)
  end
end
