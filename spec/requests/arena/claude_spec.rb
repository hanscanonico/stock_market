# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena Claude page" do
  let(:html) { response.parsed_body }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week", name: "Claude Opus") }
  let(:monkey) { create(:arena_agent, strategy_key: "random_monkey", horizon: "week", name: "Random Monkey") }

  def description = html.at("meta[name=description]")["content"]

  def finish(agent, made)
    create(:arena_round, agent: agent, horizon: "week", status: "settled", started_on: Date.new(2026, 11, 2),
                         ends_on: Date.new(2026, 11, 8), return_pct: made, benchmark_return_pct: 1)
  end

  context "with a finished round" do
    before do
      finish(opus, 0)
      finish(monkey, 2)
    end

    it "opens its search description with the answer" do
      get "/alpha-arena/claude"

      expect(description).to eq(
        "So far, no. Since Nov 2, 2026, the Claude models have finished 1 round of trading with fake money and " \
        "beaten the S&P 500 in 0. In the same rounds, an agent that picks at random beat it in 1 of 1."
      )
      expect(html.at("meta[name=robots]")&.[]("content").to_s).not_to include("noindex")
      expect(html.css("tbody th").map { |row| row.text.squish }).to eq(["Claude Opus 1 Week", "Random Monkey 1 Week"])
    end

    it "answers in French" do
      get "/fr/alpha-arena/claude"

      expect(description).to start_with("Pour l'instant, non. Depuis le 2 novembre 2026, les modèles Claude")
      expect(html.at("h1").text).to eq("Claude peut-il battre le S&P 500\u00a0?")
      expect(html.at("a[href='/fr/articles/agents-ia-trading']")).to be_present
    end
  end

  it "stays out of search until a round has finished" do
    get "/alpha-arena/claude"

    expect(response).to have_http_status(:ok)
    expect(html.at("meta[name=robots]")["content"]).to include("noindex")
    expect(html.css("table")).to be_empty
  end

  it "keeps its address from an agent of the same name" do
    expect(create(:arena_agent, name: "Claude", slug: nil).slug).to eq("claude-agent")
  end
end
