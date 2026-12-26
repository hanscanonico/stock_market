# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Limits of the MCP server" do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:token) { token_of(user) }

  before { travel_to Time.utc(2026, 12, 23, 15, 0, 20) }

  def search = call_tool("search_assets", token: token, query: "apple")

  describe "the calls of a day" do
    before { AssistantUsage.create!(user: user, used_on: Date.current, calls: 49) }

    it "stops a free user at 50, naming the limit, its end and what Pro changes", :aggregate_failures do
      expect(search["isError"]).to be(false)

      refused = search
      expect(refused["isError"]).to be(true)
      expect(refused["content"].sole["text"])
        .to eq("You have used the 50 calls a day of the free plan. They start again at 00:00 UTC. " \
               "Pro has no daily limit: http://www.example.com/pricing")
    end

    it "doesn't count a call with an argument that no tool has, and names it", :aggregate_failures do
      { "get_watchlist" => { limit: 10 }, "get_asset" => { symbol: "AAPL", in: "EUR" } }.each do |tool, arguments|
        refused = call_tool(tool, token: token, **arguments)

        expect(refused["isError"]).to be(true)
        expect(refused["content"].sole["text"]).to include(arguments.keys.last.to_s)
      end
      expect(AssistantUsage.today(user)).to eq(49)
    end

    it "gives the calls back the next day" do
      2.times { search }
      travel 1.day

      expect(search["isError"]).to be(false)
    end

    it "speaks the language of the account" do
      user.update!(locale: "fr")
      search

      expect(search["content"].sole["text"]).to include("plan gratuit", "http://www.example.com/fr/pricing")
    end

    it "never stops a Pro user, whose calls are counted too", :aggregate_failures do
      user.update!(plan: "pro")

      expect(Array.new(3) { search["isError"] }).to all(be(false))
      expect(AssistantUsage.sole.calls).to eq(52)
    end

    it "counts what is asked, not the greetings", :aggregate_failures do
      3.times { mcp_request("tools/list", token: token) }

      expect(AssistantUsage.sole.calls).to eq(49)
    end
  end

  describe "the calls of a minute" do
    before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

    it "slows both plans at 30, without a word about Pro", :aggregate_failures do
      [user, create(:user, :pro)].each do |member|
        secret = token_of(member)
        answers = Array.new(31) { call_tool("search_assets", token: secret, query: "apple") }

        expect(answers.first(30).pluck("isError")).to all(be(false))
        expect(answers.last["isError"]).to be(true)
        expect(answers.last["content"].sole["text"]).to eq("That is more than 30 calls in a minute. Try again in 40 seconds.")
      end
    end

    it "takes nothing from the day for a call it slowed, and lets the next minute start afresh", :aggregate_failures do
      31.times { search }
      expect(AssistantUsage.sole.calls).to eq(30)

      travel 40.seconds
      expect(search["isError"]).to be(false)
    end
  end
end
