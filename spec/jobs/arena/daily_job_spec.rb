# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::DailyJob do
  def stock_with_history(symbol, closes, start_date)
    asset = create(:stock, symbol: symbol)
    closes.each_with_index do |close, i|
      create(:stock_value, asset: asset, date: start_date + i.days, base_price: close)
    end
    asset
  end

  let(:day1) { Date.current - 1 }

  before do # enqueuing reads the Sentry client some examples stub
    allow(Arena::TradeEmailsJob).to receive(:perform_later)
    allow(Arena::MonkeysJob).to receive(:perform_later)
    allow(Arena::LettersJob).to receive(:perform_later)
    allow(Arena::KeptValuesJob).to receive(:perform_later)
    allow(Arena::WinnersAndLosersJob).to receive(:perform_later)
  end

  it "works out what the Claude agents sold and kept once every agent had its turn" do
    allow(Arena::WinnersAndLosersJob).to receive(:perform_later).and_call_original
    stock_with_history("M0", [100, 101], day1 - 1.day)
    create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")

    expect { described_class.perform_now }.to have_enqueued_job(Arena::WinnersAndLosersJob).once
  end

  it "values the settled rounds' first purchases once every agent had its turn" do
    allow(Arena::KeptValuesJob).to receive(:perform_later).and_call_original
    stock_with_history("M0", [100, 101], day1 - 1.day)
    create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")

    expect { described_class.perform_now }.to have_enqueued_job(Arena::KeptValuesJob).once
  end

  it "asks for the Claude models' letters once every agent had its turn" do
    allow(Arena::LettersJob).to receive(:perform_later).and_call_original
    stock_with_history("M0", [100, 101], day1 - 1.day)
    create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")

    expect { described_class.perform_now }.to have_enqueued_job(Arena::LettersJob).once
  end

  it "sets the rounds against their monkeys once every agent had its turn" do
    allow(Arena::MonkeysJob).to receive(:perform_later).and_call_original
    stock_with_history("M0", [100, 101], day1 - 1.day)
    create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")

    expect { described_class.perform_now }.to have_enqueued_job(Arena::MonkeysJob).once
  end

  it "sends the trade emails once every agent had its turn" do
    allow(Arena::TradeEmailsJob).to receive(:perform_later).and_call_original
    stock_with_history("M0", [100, 101], day1 - 1.day)
    create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")

    expect { described_class.perform_now }.to have_enqueued_job(Arena::TradeEmailsJob).once
  end

  it "opens a round and allocates on the first run" do
    3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
    agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })

    described_class.perform_now

    round = agent.reload.current_round
    expect(round.started_on).to eq(day1)
    expect(round.positions.status_open.count).to eq(2)
  end

  context "with a day in the middle of a round" do
    let(:day1) { Date.new(2026, 12, 17) }

    it "changes nothing on a second run of a day that traded", :aggregate_failures do
      stocks = Array.new(3) { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 6.days) }
      create_list(:arena_agent, 2, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 1 })
      described_class.perform_now
      [150, 100, 90].each_with_index { |close, n| create(:stock_value, asset: stocks[n], date: day1, base_price: close) }
      described_class.perform_now
      books = lambda do
        [Arena::Round, Arena::Position, Arena::Trade, Arena::Snapshot].map do |model|
          model.order(:id).map { |row| row.attributes.except("updated_at") }
        end
      end

      expect(Arena::Trade.where(executed_on: day1).group(:side).count).to eq("buy" => 2, "sell" => 2)
      expect { described_class.perform_now }.not_to(change { books.call })
    end
  end

  context "with a currency pair already dated on Saturday" do
    let(:day1) { Date.new(2026, 12, 18) }

    it "trades on Friday, the last day an asset it can hold was priced" do
      3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      pair = create(:foreign_exchange, symbol: "EURUSD=X")
      2.times { |n| create(:stock_value, asset: pair, date: day1 + n) }
      agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })

      described_class.perform_now

      expect(agent.reload.current_round.started_on).to eq(day1)
      expect(Arena::Trade.distinct.pluck(:executed_on)).to eq([day1])
    end
  end

  it "leaves today to tomorrow's run, though an Asian index has already closed" do
    3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
    index = create(:asset, symbol: "^HSI", assetable: build(:assets_index))
    2.times { |n| create(:stock_value, asset: index, date: day1 + n) }
    agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })

    described_class.perform_now

    expect(agent.reload.current_round.started_on).to eq(day1)
  end

  context "when the next week begins" do
    let(:day1) { Date.current - 8 }

    it "settles the previous round and opens a fresh one" do
      assets = Array.new(3) { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })
      described_class.perform_now # opens last week's round

      assets.each { |asset| create(:stock_value, asset: asset, date: day1 + 7, base_price: 130) }
      described_class.perform_now # settles it, opens this week's round

      settled = agent.rounds.where(status: "settled")
      expect(settled.count).to eq(1)
      expect(settled.first.rank).to eq(1)
      expect(agent.current_round.started_on).to eq(day1 + 7)
    end
  end

  context "when an agent joined the round late" do
    let(:monday) { (Date.current - 1).beginning_of_week }

    it "ranks it with the agents that played the whole round" do
      stock_with_history("SPY", [100, 100, 100, 100], monday - 3)
      full, late = [monday - 7, monday - 2].map do |started_on|
        agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")
        create(:arena_round, agent: agent, started_on: started_on, ends_on: monday - 1)
      end
      late.update!(cash_balance: 99_000)

      described_class.perform_now

      expect([full, late].map { |round| round.reload.rank }).to eq([1, 2])
    end
  end

  context "with a continuous (private) agent" do
    let(:day1) { Date.current - 2 }

    it "opens exactly one round that never settles across runs" do
      assets = Array.new(3) { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      agent = create(:arena_agent, :private_agent, strategy_key: "momentum_5d", config: { "top_n" => 2 })

      described_class.perform_now # opens the rolling round on day1
      first_round = agent.reload.current_round

      assets.each { |asset| create(:stock_value, asset: asset, date: day1 + 1, base_price: 130) }
      described_class.perform_now # rebalances, never settles

      expect(agent.rounds.count).to eq(1)
      expect(agent.rounds.where(status: "settled")).to be_empty
      expect(agent.current_round).to eq(first_round)
      expect(first_round.reload.ends_on).to be_nil
    end
  end

  context "with a paused agent" do
    let(:day1) { Date.new(2026, 12, 17) }
    let!(:stocks) { Array.new(3) { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 6.days) } }
    let(:agent) { create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 1 }) }

    def close_on(date, *closes)
      stocks.zip(closes) { |stock, close| create(:stock_value, asset: stock, date: date, base_price: close) }
      described_class.perform_now
    end

    before do
      agent
      described_class.perform_now
      agent.pause
    end

    it "values what it holds each day without trading, then finishes its round and opens no other", :aggregate_failures do
      round = agent.current_round
      expect { close_on(day1, 150, 100, 90) }.to change { round.snapshots.count }.by(1)
      expect(Arena::Trade.where(executed_on: day1)).to be_empty

      close_on(day1 + 4, 160, 100, 90)
      expect(round.reload).to be_status_settled
      expect(agent.rounds.sole).to eq(round)
      expect { close_on(day1 + 5, 170, 100, 90) }.not_to(change { [agent.rounds.count, Arena::Trade.count, Arena::Snapshot.count] })
    end

    it "opens no round for one that was paused while the day ran" do
      late = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 1 })
      allow(Arena::SnapshotService).to receive(:call).and_wrap_original do |value, **turn|
        Arena::Agent.find(late.id).pause
        value.call(**turn)
      end
      close_on(day1, 150, 100, 90)

      expect(late.rounds).to be_empty
    end

    it "trades again from the first turn after its pause", :aggregate_failures do
      close_on(day1 + 4, 160, 100, 90)
      agent.resume
      close_on(day1 + 5, 170, 100, 90)

      expect(agent.current_round.started_on).to eq(day1 + 5)
      expect(agent.current_round.positions.status_open.map(&:asset)).to eq([stocks.first])
    end
  end

  context "when an agent's turn raises" do
    it "reports the exception to Sentry with context and still processes other agents" do
      3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      failing_agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })
      healthy_agent = create(:arena_agent, strategy_key: "momentum_5d", horizon: "week", config: { "top_n" => 2 })

      allow(Sentry).to receive(:initialized?).and_return(true)
      expect(Sentry).to receive(:capture_exception).with(
        instance_of(RuntimeError),
        hash_including(extra: hash_including(agent_id: failing_agent.id, agent_slug: failing_agent.slug,
                                             horizon: "week"))
      )
      allow(Arena::RoundOpeningService).to receive(:call).and_call_original
      allow(Arena::RoundOpeningService).to receive(:call).with(agent: failing_agent, on: anything)
                                                         .and_raise(RuntimeError, "boom")

      described_class.perform_now

      expect(failing_agent.reload.current_round).to be_nil
      expect(healthy_agent.reload.current_round).to be_present
    end
  end

  describe "Claude decision pre-pass" do
    before do
      3.times { |n| stock_with_history("M#{n}", [100, 100, 100, 100, 100, 101 + n], day1 - 5.days) }
      allow(Arena::ClaudeDecisionService).to receive(:call)
    end

    it "requests a decision for each Claude agent that opens a round today, before it trades" do
      claude = create(:arena_agent, strategy_key: "claude_sonnet", horizon: "week")
      create(:arena_agent, strategy_key: "momentum_5d", horizon: "week")
      calls = []
      allow(Arena::ClaudeDecisionService).to receive(:call) { |agent:, as_of:| calls << [:decide, agent, as_of] }
      allow(Arena::RoundOpeningService).to receive(:call).and_wrap_original do |original, agent:, on:|
        calls << [:open, agent, on]
        original.call(agent: agent, on: on)
      end

      described_class.perform_now

      expect(calls.select { |call| call.second == claude }).to eq([[:decide, claude, day1], [:open, claude, day1]])
      expect(calls.count { |call| call.first == :decide }).to eq(1)
    end

    it "records the names the decisions were offered, those of a day whose recording failed too" do
      claude = create(:arena_agent, strategy_key: "claude_opus", horizon: "week")
      candidates = [offered("M0", "Momentum Rider"), offered("M1", "Dog Catcher")]
      [day1 - 7, day1].each do |day|
        create(:arena_decision, agent: claude, as_of: day, picks: [{ "symbol" => "M0" }],
                                input_payload: { "portfolio" => { "top_n" => 5 }, "candidates" => candidates })
      end

      expect { described_class.perform_now }.to change(Arena::Offer, :count).from(0).to(4)
    end

    it "trades though the offers couldn't be recorded" do
      allow(Arena::OfferRecordingService).to receive(:call).and_raise(RuntimeError, "boom")
      claude = create(:arena_agent, strategy_key: "claude_sonnet", horizon: "week")

      described_class.perform_now

      expect(claude.reload.current_round).to be_present
    end

    it "skips a Claude agent whose round neither opens nor rebalances today" do
      claude = create(:arena_agent, strategy_key: "claude_opus", horizon: "week")
      create(:arena_round, agent: claude, started_on: day1, ends_on: day1.end_of_week)

      described_class.perform_now

      expect(Arena::ClaudeDecisionService).not_to have_received(:call)
    end

    context "with coins priced on Saturday and shares closed since Friday" do
      let(:day1) { Date.new(2026, 12, 18) }
      let(:saturday) { day1 + 1 }
      let(:claude) { create(:arena_agent, strategy_key: "claude_opus", horizon: "year") }

      before do
        coin = create(:crypto, symbol: "BTC-USD")
        [day1, saturday].each { |date| create(:stock_value, asset: coin, date: date) }
      end

      it "leaves a Claude agent with its book" do
        create(:arena_round, agent: claude, started_on: day1 - 1, ends_on: day1.end_of_year)

        described_class.perform_now

        expect(Arena::ClaudeDecisionService).not_to have_received(:call)
      end

      it "still asks one whose round opens" do
        claude

        described_class.perform_now

        expect(Arena::ClaudeDecisionService).to have_received(:call).with(agent: claude, as_of: saturday)
      end
    end

    it "requests a decision for a Claude agent due to rebalance" do
      claude = create(:arena_agent, strategy_key: "claude_opus", horizon: "year")
      create(:arena_round, agent: claude, started_on: day1 - 1, ends_on: (day1 - 1).end_of_year)

      described_class.perform_now

      expect(Arena::ClaudeDecisionService).to have_received(:call).with(agent: claude, as_of: day1)
    end

    context "when one agent's request raises" do
      it "still requests the others and runs every agent's turn" do
        failing = create(:arena_agent, strategy_key: "claude_haiku", horizon: "week")
        healthy = create(:arena_agent, strategy_key: "claude_opus", horizon: "week")
        allow(Arena::ClaudeDecisionService).to receive(:call).with(agent: failing, as_of: day1)
                                                             .and_raise(RuntimeError, "boom")

        described_class.perform_now

        expect(Arena::ClaudeDecisionService).to have_received(:call).with(agent: healthy, as_of: day1)
        expect([failing.reload.current_round, healthy.reload.current_round]).to all(be_present)
      end
    end

    context "with the Anthropic account unavailable" do
      it "stops after the first request, reports once and still runs every agent's turn" do
        agents = %w[claude_haiku claude_sonnet claude_opus].map { |key| create(:arena_agent, strategy_key: key) }
        error = Arena::ClaudeDecisionService::AccountUnavailableError.new("invalid x-api-key")
        allow(Arena::ClaudeDecisionService).to receive(:call).and_raise(error)
        allow(Sentry).to receive_messages(initialized?: true, capture_exception: nil)

        described_class.perform_now

        expect(Arena::ClaudeDecisionService).to have_received(:call).once
        expect(Sentry).to have_received(:capture_exception).once.with(
          error, hash_including(extra: hash_including(held_agent_slugs: match_array(agents.map(&:slug))))
        )
        expect(agents.map { |agent| agent.reload.current_round }).to all(be_present)
      end
    end
  end
end
