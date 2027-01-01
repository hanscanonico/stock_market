# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::BookSplit do
  let(:splits_on) { Date.new(2014, 12, 1) }

  # Closes on each weekday from +from+ to +to+, the strategy gaining +own+ and the index +held+ percent a day.
  def curves(from, to, own: 0.03, held: 0.04)
    days = (from..to).to_a
    [own, held].map { |pct| days.each_with_index.map { |day, index| [day.iso8601, 100_000 * ((1 + (pct / 100))**index)] } }
  end

  def split(from, to = Date.new(2026, 6, 30), **)
    equity, benchmark = curves(from, to, **)
    described_class.new(equity: equity, benchmark: benchmark, splits_on: splits_on)
  end

  it "cuts at the last weekday close before the month after the text, and the two parts multiply into the whole", :aggregate_failures do
    cut = split(Date.new(2006, 2, 7))

    expect([cut.before.last_on, cut.since.first_on, cut.since.counted_from]).to eq([Date.new(2014, 11, 28), Date.new(2014, 11, 28), splits_on])
    expect(cut.before.growth * cut.since.growth).to be_within(1e-9).of(cut.growth)
    expect(cut.growth).to be_within(1e-6).of(1.0003**(Date.new(2026, 6, 30) - Date.new(2006, 2, 7)).to_i)
  end

  Arena::Book.all.to_a.each do |book|
    it "multiplies its two parts into the whole for #{book.id}" do
      store_book_test(book, from: [book.splits_on << 96, Date.new(1993, 1, 29)].max)
      test = Arena::Backtest.books.sole
      cut = described_class.new(equity: test.equity, benchmark: test.benchmark, splits_on: book.splits_on)

      expect([cut.before, cut.since].compact.map(&:growth).reduce(:*)).to be_within(1e-9).of(cut.growth)
    end
  end

  it "says nothing before the text with less than five years of prices", :aggregate_failures do
    full, short = [Date.new(2009, 12, 1), Date.new(2009, 12, 2)].map { |from| split(from) }

    expect([full.before&.first_on, full.too_short?]).to eq([Date.new(2009, 12, 1), false])
    expect([short.before, short.too_short?, short.funds_after_book?]).to eq([nil, true, false])
    expect(short.since.first_on).to eq(Date.new(2014, 11, 28))
  end

  it "counts the whole test as since the text once its funds came later", :aggregate_failures do
    late = split(Date.new(2015, 3, 2))

    expect([late.funds_after_book?, late.too_short?, late.before]).to eq([true, false, nil])
    expect(late.since.first_on).to eq(Date.new(2015, 3, 2))
    expect(late.since.growth).to be_within(1e-9).of(late.growth)
    expect(late.lead.split_on).to be_nil
  end

  context "with under a year of closes since the text" do
    it "says nothing since it, a day short of a year", :aggregate_failures do
      short = split(Date.new(2006, 2, 7), Date.new(2015, 11, 27))

      expect([short.since, short.too_recent?, short.before.last_on]).to eq([nil, true, Date.new(2014, 11, 28)])
    end

    it "says it from the first close a year on, a Monday here" do
      expect(split(Date.new(2006, 2, 7), Date.new(2015, 11, 30)).since.last_on).to eq(Date.new(2015, 11, 30))
    end

    it "says it on the very day a year on" do
      equity, benchmark = curves(Date.new(2006, 2, 7), Date.new(2015, 12, 31))
      since = described_class.new(equity: equity, benchmark: benchmark, splits_on: Date.new(2015, 1, 1)).since

      expect([since.first_on, since.last_on]).to eq([Date.new(2014, 12, 31), Date.new(2015, 12, 31)])
    end

    it "says nothing since a text that came out after the last close, or the month of it", :aggregate_failures do
      equity, benchmark = curves(Date.new(2006, 2, 7), Date.new(2026, 6, 30))
      [Date.new(2026, 7, 1), Date.new(2030, 1, 1)].each do |later|
        cut = described_class.new(equity: equity, benchmark: benchmark, splits_on: later)

        expect([cut.too_recent?, cut.before.last_on, cut.lead.split_on]).to eq([true, Date.new(2026, 6, 30), Date.new(2026, 6, 30)])
      end
    end
  end

  it "gives each year's return, the worst fall and the verdict against holding, rounded by the page alone", :aggregate_failures do
    since = split(Date.new(2006, 2, 7)).since

    expect(since.annual_return_pct).to be_within(1e-6).of(((1.0003**365.25) - 1) * 100)
    expect([since.max_drawdown_pct, since.held_max_drawdown_pct, since.verdict]).to eq([0, 0, :behind])
  end

  context "with a fall" do
    def fallen(from, to)
      equity, benchmark = curves(from, to)
      { equity: equity.map { |day, value| [day, day == "2016-06-01" ? value * 0.8 : value] },
        benchmark: benchmark.map { |day, value| [day, day == "2016-06-01" ? value * 0.5 : value] } }
    end

    it "sets since the text beside the mix of the index and cash that fell as much, with the words of a test's page", :aggregate_failures do
      since = described_class.new(**fallen(Date.new(2006, 2, 7), Date.new(2026, 6, 30)), splits_on: splits_on).since
      held = fallen(Date.new(2014, 11, 28), Date.new(2026, 6, 30))[:benchmark].filter_map do |day, value|
        [Date.iso8601(day), value] if Date.iso8601(day).on_weekday?
      end
      plain = Arena::SameFall.new(fall_pct: since.max_drawdown_pct, benchmark: held).mix

      expect([since.max_drawdown_pct.round, since.held_max_drawdown_pct.round]).to eq([-20, -50])
      expect([since.mix_share_pct, since.mix_annual_return_pct.round(6)]).to eq([plain.shown_share_pct, ((((plain.final_value / held.first.last)**(365.25 / (held.last.first - held.first.first))) - 1) * 100).round(6)])
      expect(since.mix_verdict).to eq(:ahead)
    end

    it "sets no mix beside the part before the text" do
      before = described_class.new(**fallen(Date.new(2006, 2, 7), Date.new(2026, 6, 30)), splits_on: Date.new(2020, 1, 1)).before

      expect([before.max_drawdown_pct.round, before.mix_share_pct, before.mix_annual_return_pct]).to eq([-20, nil, nil])
    end
  end

  it "follows the strategy in percent of the index from the first day, at each month's end and the last day", :aggregate_failures do
    equity, benchmark = curves(Date.new(2006, 2, 7), Date.new(2006, 4, 12))
    benchmark = benchmark.map { |day, value| [day, value * 2] }
    lead = described_class.new(equity: equity, benchmark: benchmark, splits_on: Date.new(2006, 3, 1)).lead

    expect(lead.rows.map(&:first)).to eq([Date.new(2006, 2, 7), Date.new(2006, 2, 28), Date.new(2006, 3, 31), Date.new(2006, 4, 12)])
    expect([lead.rows.first.last, lead.split_on]).to eq([100, Date.new(2006, 2, 28)])
    expect(lead.rows.last.last).to be < 100
  end
end
