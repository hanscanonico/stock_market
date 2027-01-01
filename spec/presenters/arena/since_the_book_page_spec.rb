# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::SinceTheBookPage do
  it "waits for every book's test, so that its counts cover them all" do
    Arena::Book.all.drop(1).each { |book| store_book_test(book) }

    expect(described_class.build).to be_nil
  end

  it "counts as falling less one whose fall, rounded, is smaller than the index's, not one that ties it" do
    falls = { "permanent" => [-20, -50], "swensen" => [-30.4, -29.6], "ivy" => [-30.6, -30.4] }
    stored = Arena::Book.all.to_h do |book|
      own, held = falls.fetch(book.id, [-50, -50])
      since = Arena::BookSplit::Part.new(**Arena::BookSplit::Part.members.index_with(nil), max_drawdown_pct: own, held_max_drawdown_pct: held)
      [book.id, [instance_double(Arena::BookSplit, since: since), Date.new(2026, 6, 30)]]
    end

    expect(described_class.new(stored).fell_less).to eq(1)
  end

  it "leaves one too recent to say out of the counts since the texts", :aggregate_failures do
    store_book_tests({ "golden_butterfly" => { through: Date.new(2016, 8, 31) } }, from: Date.new(2004, 6, 30))
    page = described_class.build

    expect(page.measured_since.map { |row| row.book.id }).not_to include("golden_butterfly")
    expect([page.rows.size, page.measured_since.size, page.fell_less]).to eq([7, 6, 6])
    expect(page.data_through).to eq(Date.new(2026, 6, 30))
    expect(described_class.row_for(Arena::Classic.find("golden_butterfly"))).to be_nil
  end

  context "with every book's test" do
    before do
      store_book_tests({ "ivy" => { since: 12 }, "ninety_ten" => { since: 10.2, before: 9 },
                         "golden_butterfly" => { before: 7.7 }, "dual_momentum" => { before: 7 } },
                       from: Date.new(2004, 6, 30))
    end

    let(:page) { described_class.build }

    it "counts against the S&P 500 since each text, and before it where five years of prices or more allow", :aggregate_failures do
      expect([page.since_count(:ahead), page.since_count(:level), page.rows.size]).to eq([1, 1, 7])
      expect(page.measured_before.map { |row| row.book.id }).to eq(%w[ninety_ten all_weather dual_momentum golden_butterfly])
      expect([page.before_count(:ahead), page.before_count(:level), page.before_count(:behind)]).to eq([1, 2, 1])
      expect(page.data_through).to eq(Date.new(2026, 6, 30))
    end

    it "sets those that made less and fell less beside the plain mix that fell as much, and counts those that fell less", :aggregate_failures do
      expect(page.fell_less).to eq(7)
      expect(%i[ahead level behind].sum { |verdict| page.beside_mix(verdict).size }).to eq(5)
      expect(page.beside_mix(:ahead).map { |row| row.book.id }).not_to include("ivy", "ninety_ten")
    end

    it "gives a strategy's own page its row, and none to one without a text", :aggregate_failures do
      expect(described_class.row_for(Arena::Classic.find("all_weather")).book.id).to eq("all_weather")
      expect(described_class.row_for(Arena::Example.find("rsi_2", "SPY"))).to be_nil
      expect(described_class.row_for(Arena::Classic.find("sixty_forty"))).to be_nil
    end
  end
end
