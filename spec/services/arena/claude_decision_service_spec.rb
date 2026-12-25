# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ClaudeDecisionService do
  let(:messages_api) { instance_double(Anthropic::Resources::Messages) }
  let(:client) { instance_double(Anthropic::Client, messages: messages_api) }
  let(:sent) { [] }
  let(:as_of) { Date.current - 1 }
  let(:agent) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week", config: { "top_n" => 2 }) }
  let!(:leader) { stock_with_history("LEAD", 130) }
  let!(:runner_up) { stock_with_history("RUNR", 120) }

  def stock_with_history(symbol, final_close, through: as_of)
    asset = create(:stock, symbol: symbol, currency: "USD")
    closes = [100, 100, 100, 100, 100, final_close]
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: through - (closes.size - 1 - i).days, base_price: close)
    end
    asset
  end

  def reply(body, stop_reason: "end_turn")
    Anthropic::Models::Message.new(
      id: "msg_1", type: "message", role: "assistant", model: agent.strategy.model, stop_reason: stop_reason,
      content: [{ type: "text", text: body.is_a?(String) ? body : body.to_json }],
      usage: { input_tokens: 1500, output_tokens: 250 }
    )
  end

  def stub_reply(body, stop_reason: "end_turn")
    allow(messages_api).to receive(:create) do |**params|
      sent << params
      reply(body, stop_reason: stop_reason)
    end
  end

  def api_status_error(status, type, message, error_code = nil)
    error = { type: type, message: message, details: error_code && { error_code: error_code } }.compact
    Anthropic::Errors::APIStatusError.for(url: URI("https://api.anthropic.com"), status: status, headers: {},
                                          body: { type: "error", error: error }, request: nil, response: nil)
  end

  def candidate_symbols(decision)
    decision.input_payload["candidates"].pluck("symbol")
  end

  context "with a valid reply" do
    before do
      stub_reply({ picks: [{ symbol: "RUNR", reason: "Steady climb." }, { symbol: "LEAD", reason: "Strongest trend." }],
                   rationale: "Owning the two strongest trends." })
    end

    it "records a succeeded decision with the picks in order, rationale and token usage" do
      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      expect(decision).to be_persisted
      expect(decision).to have_attributes(status: "succeeded", model: "claude-opus-5-6", as_of: as_of,
                                          rationale: "Owning the two strongest trends.",
                                          input_tokens: 1500, output_tokens: 250)
      expect(decision.picks).to eq([
        { "symbol" => "RUNR", "asset_id" => runner_up.id, "reason" => "Steady climb." },
        { "symbol" => "LEAD", "asset_id" => leader.id, "reason" => "Strongest trend." }
      ])
    end

    it "asks the agent's model for schema-constrained JSON" do
      described_class.call(agent: agent, as_of: as_of, client: client)

      expect(sent.sole).to include(model: "claude-opus-5-6")
      expect(sent.sole.dig(:output_config, :format_, :type)).to eq(:json_schema)
    end

    it "reads the last text, the one that follows the schema" do
      message = reply({ picks: [{ symbol: "LEAD", reason: "Trend." }], rationale: "Trend." })
      message.content.unshift(Anthropic::Models::TextBlock.new(text: "Here is my ranking.", citations: nil))
      allow(messages_api).to receive(:create).and_return(message)

      expect(described_class.call(agent: agent, as_of: as_of, client: client).picks.pluck("symbol")).to eq(["LEAD"])
    end

    it "stores only data dated on or before as_of in the input payload" do
      create(:stock_value, asset: leader, date: as_of + 1, base_price: 777.77)

      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      lead_row = decision.input_payload["candidates"].find { |row| row["symbol"] == "LEAD" }
      expect(lead_row).to include("last_close" => 130.0, "last_close_date" => as_of.iso8601)
      expect(decision.input_payload.to_json).not_to include("777.77")
      # Market data only: portfolio's round_ends_on is as_of + 1 on the last day before a round ends.
      expect(decision.input_payload["candidates"].to_json).not_to include((as_of + 1).iso8601)
    end

    it "shortlists the house analysts' top picks, flagged by analyst" do
      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      lead_row = decision.input_payload["candidates"].find { |row| row["symbol"] == "LEAD" }
      expect(lead_row["flagged_by"]).to include("Momentum Rider")
    end

    it "shortlists a held position no analyst flags, with its entry price" do
      stale = stock_with_history("OLDY", 90, through: as_of - 20)
      round = create(:arena_round, agent: agent, started_on: as_of.beginning_of_week, ends_on: as_of.end_of_week)
      create(:arena_position, round: round, asset: stale, entry_price: 100, entry_date: as_of.beginning_of_week)

      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      oldy_row = decision.input_payload["candidates"].find { |row| row["symbol"] == "OLDY" }
      expect(oldy_row).to include("flagged_by" => [], "holding" => include("entry_price" => 100.0))
      expect(decision.input_payload.dig("portfolio", "opening_new_round")).to be(false)
    end
  end

  context "with invalid, duplicate and surplus picks" do
    it "keeps the valid picks up to top_n + hysteresis band and records what was dropped" do
      stock_with_history("THRD", 110)
      stub_reply({ picks: [{ symbol: "LEAD", reason: "a" }, { symbol: "FAKE", reason: "b" },
                           { symbol: "LEAD", reason: "c" }, { symbol: "RUNR", reason: "d" },
                           { symbol: "THRD", reason: "e" }],
                   rationale: "Mixed." })

      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      expect(decision.status).to eq("succeeded")
      expect(decision.picks.pluck("asset_id")).to eq([leader.id, runner_up.id])
      expect(decision.dropped_symbols).to eq([
        { "symbol" => "FAKE", "reason" => "not_in_shortlist" },
        { "symbol" => "LEAD", "reason" => "duplicate" },
        { "symbol" => "THRD", "reason" => "over_limit" }
      ])
    end
  end

  context "with a failure" do
    before { allow(Sentry).to receive_messages(initialized?: true, capture_exception: nil) }

    it "records a reply with only unknown symbols as failed" do
      stub_reply({ picks: [{ symbol: "FAKE", reason: "?" }], rationale: "Hallucinated." })

      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      expect(decision).to have_attributes(status: "failed", picks: [], error_message: include("no valid picks"))
    end

    it "records a malformed reply as failed and reports it to Sentry" do
      stub_reply("not json at all")

      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      expect(decision).to have_attributes(status: "failed", error_message: include("JSON::ParserError"),
                                          input_tokens: 1500)
      expect(decision.input_payload["candidates"]).to be_present
      expect(Sentry).to have_received(:capture_exception)
        .with(instance_of(JSON::ParserError),
              extra: hash_including(agent_slug: agent.slug, model: "claude-opus-5-6"))
    end

    it "records a reply off the schema as failed" do
      stub_reply({ choices: %w[LEAD] })

      expect(described_class.call(agent: agent, as_of: as_of, client: client).error_message).to include("schema")
    end

    it "records an API error as failed and reports the error class to Sentry" do
      error = Anthropic::Errors::APIConnectionError.new(url: URI("https://api.anthropic.com"))
      allow(messages_api).to receive(:create).and_raise(error)

      decision = described_class.call(agent: agent, as_of: as_of, client: client)

      expect(decision).to have_attributes(status: "failed", input_tokens: nil,
                                          error_message: include("APIConnectionError"))
      expect(Sentry).to have_received(:capture_exception)
        .with(error, extra: hash_including(agent_slug: agent.slug, model: "claude-opus-5-6",
                                           error_class: "Anthropic::Errors::APIConnectionError"))
    end

    it "records a bad request that is not about the account as failed" do
      allow(messages_api).to receive(:create).and_raise(api_status_error(400, "invalid_request_error", "bad field"))

      expect(described_class.call(agent: agent, as_of: as_of, client: client)).to have_attributes(status: "failed")
    end
  end

  context "with a key or account failure" do
    before { allow(Sentry).to receive_messages(initialized?: true, capture_exception: nil) }

    def expect_account_unavailable(client_arg: client)
      expect { described_class.call(agent: agent, as_of: as_of, client: client_arg) }
        .to raise_error(described_class::AccountUnavailableError)
      expect(agent.decisions).to be_empty
      expect(Sentry).not_to have_received(:capture_exception)
    end

    it "raises on a missing ANTHROPIC_API_KEY and records no decision" do
      stub_const("ENV", ENV.to_h.merge("ANTHROPIC_API_KEY" => ""))

      expect_account_unavailable(client_arg: nil)
    end

    {
      "a revoked or invalid key" => [401, "authentication_error", "invalid x-api-key", nil],
      "an empty credit balance" => [400, "invalid_request_error", "Your credit balance is too low", nil],
      "a billing error" => [402, "billing_error", "billing issue", nil],
      "a reached spend limit" => [400, "invalid_request_error", "limit", "enforced_spend_limit_reached"]
    }.each do |label, (status, type, message, code)|
      it "raises on #{label} and records no decision" do
        allow(messages_api).to receive(:create).and_raise(api_status_error(status, type, message, code))

        expect_account_unavailable
      end
    end
  end

  context "with a reply that broke the schema" do
    let(:whole) { reply({ picks: [{ symbol: "LEAD", reason: "Trend." }], rationale: "Trend." }) }
    let(:broken) { reply('{"picks": [', stop_reason: "schema_enforcement_failed") }

    def decision = described_class.call(agent: agent, as_of: as_of, client: client)

    it "asks once more, and counts the tokens of both", :aggregate_failures do
      allow(messages_api).to receive(:create).and_return(broken, whole)

      expect(decision).to have_attributes(status: "succeeded", input_tokens: 3000, output_tokens: 500)
      expect(messages_api).to have_received(:create).twice
    end

    it "keeps the tokens of the first one if the second can't be sent" do
      replies = [broken]
      allow(messages_api).to receive(:create) { replies.shift || raise(api_status_error(529, "overloaded_error", "overloaded")) }

      expect(decision).to have_attributes(status: "failed", input_tokens: 1500, output_tokens: 250)
    end

    it "gives up after the second one", :aggregate_failures do
      allow(messages_api).to receive(:create).and_return(broken)

      expect(decision).to have_attributes(status: "failed", error_message: include("schema_enforcement_failed"))
      expect(messages_api).to have_received(:create).twice
    end
  end

  context "with a round opened by an earlier model" do
    let(:as_of) { Date.new(2026, 12, 23) }
    let(:monday) { Date.new(2026, 12, 21) }

    before { stub_reply({ picks: [{ symbol: "LEAD", reason: "Trend." }], rationale: "Trend." }) }

    def model_asked
      recorded = described_class.call(agent: agent, as_of: as_of, client: client).model
      sent.sole[:model].tap { |model| expect(recorded).to eq(model) }
    end

    def open_round(started_on) = create(:arena_round, agent: agent, started_on: started_on, ends_on: started_on.end_of_week)

    it "asks that model until the round ends" do
      open_round(monday)
      create(:arena_decision, agent: agent, as_of: monday, model: "claude-opus-5-5")

      expect(model_asked).to eq("claude-opus-5-5")
    end

    it "asks the current model for the next round" do
      open_round(monday - 7)
      create(:arena_decision, agent: agent, as_of: monday - 7, model: "claude-opus-5-5")

      expect(model_asked).to eq("claude-opus-5-6")
    end

    it "leaves a model that never answered" do
      open_round(monday)
      create(:arena_decision, agent: agent, as_of: monday, model: "claude-opus-4-1", status: "failed")

      expect(model_asked).to eq("claude-opus-5-6")
    end
  end

  context "with a decision already recorded for the day" do
    it "returns it without calling the API again" do
      stub_reply({ picks: [{ symbol: "LEAD", reason: "Trend." }], rationale: "Trend." })
      first = described_class.call(agent: agent, as_of: as_of, client: client)

      second = described_class.call(agent: agent, as_of: as_of, client: client)

      expect(second).to eq(first)
      expect(sent.size).to eq(1)
    end
  end

  context "with the same situation for two models" do
    it "sends Haiku and Opus the identical prompt and shortlist" do
      haiku = create(:arena_agent, strategy_key: "claude_haiku", horizon: "week", config: { "top_n" => 2 })
      stub_reply({ picks: [{ symbol: "LEAD", reason: "Trend." }], rationale: "Trend." })

      described_class.call(agent: agent, as_of: as_of, client: client)
      described_class.call(agent: haiku, as_of: as_of, client: client)

      expect(sent.pluck(:model)).to eq(%w[claude-opus-5-6 claude-haiku-5-5])
      expect(sent.map { |params| params.except(:model) }.uniq.size).to eq(1)
    end
  end
end
