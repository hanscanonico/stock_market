# frozen_string_literal: true

require "rails_helper"

RSpec.describe MarketEvents::AnswerService do
  let(:stock) { create(:stock, symbol: "NVDA") }

  def seed(asset, closes, from: Date.new(1990, 1, 1))
    sessions = (from..).lazy.select(&:on_weekday?).first(closes.size)
    seed_asset_values(asset, sessions) { |_date, i| { open: closes[i], close: closes[i] } }
    sessions
  end

  # 100 at first; the closes of +falls+ are 4% under the one before, and those of +bounces+ 10% above it.
  def closes(size, falls:, bounces: [])
    steps = Hash.new(1).merge(falls.index_with(0.96), bounces.index_with(1.1))
    (1...size).each_with_object([100.0]) { |session, all| all << (all.last * steps[session]) }
  end

  def answer(slug, asset = stock) = described_class.call(asset: asset, event: MarketEvent.find(slug))

  describe "one case per episode" do
    let!(:sessions) { seed(stock, closes(200, falls: [30, 31, 51, 71, 93])) }

    it "counts a new case only a month of sessions after the last one" do
      expect(answer("falls-3-percent-in-a-day").cases.map(&:date)).to eq(sessions.values_at(30, 51, 93))
    end

    it "keeps the last case, the sessions since, the last close and its date", :aggregate_failures do
      result = answer("falls-3-percent-in-a-day")

      expect(result.last_case.date).to eq(sessions[93])
      expect(result.sessions_since_last).to eq(199 - 93)
      expect(result.last_close).to be_within(1e-4).of(100 * (0.96**5))
      expect(result.as_of).to eq(sessions.last)
    end

    it "gives the close and what followed a week, a month, three months and a year later", :aggregate_failures do
      first = answer("falls-3-percent-in-a-day").cases.first

      expect(first.close).to be_within(1e-6).of(96)
      expect(first.changes.first(3)).to match([be_within(1e-6).of(-4), be_within(1e-6).of(-7.84), be_within(1e-6).of(-15.0653125)])
      expect(first.changes.last).to be_nil
    end
  end

  describe "small samples" do
    def with_falls(count)
      seed(stock, closes((count * 25) + 200, falls: Array.new(count) { |i| 25 * (i + 1) }))
      answer("falls-3-percent-in-a-day")
    end

    it "gives no share and no comparison with chance under 20 cases", :aggregate_failures do
      result = with_falls(19)

      expect(result).not_to be_enough
      expect(result.rows).to all(have_attributes(chance: nil, enough?: false))
    end

    it "compares the cases with chance from 20 on", :aggregate_failures do
      result = with_falls(20)

      expect(result).to be_enough
      expect(result.rows.first(3)).to all(have_attributes(enough?: true, chance: be_a(MarketEvents::Chance)))
    end

    it "leaves out a horizon that fewer than 20 cases have reached" do
      result = with_falls(20)

      expect(result.rows.last.cases.total).to be < 20
      expect(result.rows.last).to have_attributes(enough?: false, chance: nil)
    end
  end

  describe "the comparison with chance" do
    let(:falls) { Array.new(30) { |i| 25 * (i + 1) } }

    it "calls rare a week that random groups of ordinary days almost never match", :aggregate_failures do
      seed(stock, closes(1_100, falls: falls, bounces: falls.map(&:succ)))
      week = answer("falls-3-percent-in-a-day").rows.first

      expect(week.cases.change).to be_within(1e-6).of(10)
      expect(week.any.change).to eq(0)
      expect(week.chance).to be_rare.and be_higher
    end

    it "finds nothing rare in what followed like any day", :aggregate_failures do
      seed(stock, closes(1_100, falls: falls))
      week = answer("falls-3-percent-in-a-day").rows.first

      expect(week.chance).not_to be_rare
      expect(week.chance.share).to eq(100)
    end

    it "draws the same groups at each visit" do
      seed(stock, closes(1_100, falls: falls, bounces: falls.map { |fall| fall + 3 }))
      first_visit = answer("falls-3-percent-in-a-day").rows.map { |row| row.chance&.share }

      expect(answer("falls-3-percent-in-a-day").rows.map { |row| row.chance&.share }).to eq(first_visit)
    end
  end

  describe "any day" do
    let!(:sessions) { seed(stock, closes(260, falls: [100])) }

    it "starts with the first close that could be a case", :aggregate_failures do
      result = answer("falls-10-percent-in-a-week")

      expect(result.first_date).to eq(sessions[5])
      expect(result.rows.first.any.total).to eq(260 - 5 - 5)
    end

    it "says whether the event happened at the last close", :aggregate_failures do
      expect(answer("falls-3-percent-in-a-day").again).to be(false)

      seed(stock, [90], from: sessions.last + 1)
      expect(answer("falls-3-percent-in-a-day").again).to be(true)
    end

    it "keeps the year's lowest and highest closes before the next one", :aggregate_failures do
      result = answer("highest-close-in-a-year")

      expect(result.high).to eq(100)
      expect(result.low).to be_within(1e-6).of(96)
    end

    it "leaves out the close a year before the next one", :aggregate_failures do
      other = create(:stock, symbol: "MSFT")
      seed(other, [150.0, 120.0] + ([100.0] * 249) + [99.0])
      result = answer("highest-close-in-a-year", other)

      expect(result.high).to eq(120)
      expect(result.low).to eq(99)
    end
  end

  it "counts a week of a coin in seven sessions" do
    coin = create(:crypto, symbol: "BTC-USD")
    seed(coin, closes(400, falls: [50]))

    expect(answer("falls-3-percent-in-a-day", coin).rows.map(&:sessions)).to eq([7, 30, 91, 365])
  end

  it "answers nothing without enough closes" do
    seed(stock, [100] * 100)

    expect(answer("golden-cross")).to be_nil
  end

  describe "golden and death crosses" do
    let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
    let(:cycle) { ([100] * 210) + ([110] * 90) + ([50] * 160) + ([130] * 190) + ([60] * 150) + ([140] * 300) }
    let(:crosses) { Articles::AverageCrossesService.call(symbol: "^GSPC") }

    before { seed(index, cycle) }

    it "finds the crosses of /golden-death-crosses, each one counted", :aggregate_failures do
      %w[golden death].each do |kind|
        found = crosses.crosses.select { |cross| cross.golden == (kind == "golden") }
        expect(answer("#{kind}-cross", index).cases.map { |cross| [cross.date, cross.close] }).to eq(found.map { [it.date, it.close] })
      end
    end

    it "gives the figures of /golden-death-crosses three months and a year later, for the crosses and any day" do
      %w[golden death].each do |kind|
        rows = answer("#{kind}-cross", index).rows.values_at(2, 3)
        shared = Articles::AverageCrossesService::HORIZONS.values_at(0, 2)

        expect(rows.map(&:sessions)).to eq(shared)
        expect(rows.map(&:cases)).to eq(crosses.outcomes[kind.to_sym].values_at(0, 2))
        expect(rows.map(&:any)).to eq(crosses.outcomes[:any].values_at(0, 2))
      end
    end

    it "counts two crosses even a few sessions apart" do
      hits = Array.new(cycle.size) { |session| [400, 405].include?(session) }
      allow(MarketEvents::HitsService).to receive(:call).and_return(MarketEvents::HitsService::Found.new(first: 199, hits: hits))

      expect(answer("golden-cross", index).cases.size).to eq(2)
    end
  end
end
