# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaSinceTheBookHelper do
  describe "#arena_book_count" do
    def count(part, *counts, level: 0) = CGI.unescapeHTML(helper.arena_book_count(part, *counts, level: level, only: "Ivy portfolio"))

    it "counts none, some or all of them, then those about level, as the figures stand", :aggregate_failures do
      expect(count("since", 0, 7))
        .to eq("Since the book, letter or article that made each one known, none of these 7 famous strategies has done better than the S&P 500.")
      expect(count("since", 2, 7, level: 1)).to include("2 of these 7 famous strategies have done better than the S&P 500, and 1 about as well.")
      expect(count("since", 7, 7)).to include("all 7 of these famous strategies have done better")
      expect(count("before", 1, 5, level: 3)).to eq("Before it, 1 of the 5 with five years of prices or more had done better, and 3 about as well.")
      expect(count("before", 0, 5)).to eq("Before it, none of the 5 with five years of prices or more had done better.")
      expect(count("before", 5, 5)).to eq("Before it, all 5 with five years of prices or more had done better.")
    end

    it "says it's too soon to tell with none measured" do
      expect([count("since", 0, 0), count("before", 0, 0)])
        .to eq(["It's too soon to tell how these famous strategies have done since the book, letter or article that made each one known: " \
                "none has a year of prices since.", "Before it, none had five years of prices or more, too few to tell."])
    end

    it "names the only one measured, ahead, level or behind", :aggregate_failures do
      expect(count("since", 1, 1)).to eq("Since the book, letter or article that made it known, Ivy portfolio, the only one of these famous " \
                                         "strategies with a year of prices since, has done better than the S&P 500.")
      expect(count("since", 0, 1, level: 1)).to end_with("has done about as well as the S&P 500.")
      expect(count("since", 0, 1)).to end_with("hasn't done as well as the S&P 500.")
      expect([count("before", 1, 1), count("before", 0, 1, level: 1), count("before", 0, 1)])
        .to eq(["Before it, Ivy portfolio, the only one with five years of prices or more, had done better.",
                "Before it, Ivy portfolio, the only one with five years of prices or more, had done about as well.",
                "Before it, Ivy portfolio, the only one with five years of prices or more, hadn't done as well."])
    end

    it "counts in French, from none measured to all", :aggregate_failures do
      I18n.with_locale(:fr) do
        expect(count("since", 0, 0)).to start_with("Il est trop tôt pour dire comment ces stratégies célèbres ont fait")
        expect(count("since", 0, 1)).to include("Ivy portfolio, la seule de ces stratégies célèbres à compter un an de cours depuis, a fait moins bien que le S&P 500.")
        expect(count("since", 0, 7)).to include("aucune de ces 7 stratégies célèbres n'a fait mieux que le S&P 500.")
        expect(count("since", 2, 7)).to include("2 de ces 7 stratégies célèbres ont fait mieux")
        expect(count("since", 7, 7)).to include("chacune de ces 7 stratégies célèbres a fait mieux")
        expect(count("before", 0, 0)).to eq("Avant, aucune n'avait au moins cinq ans de cours, trop peu pour le dire.")
        expect(count("before", 0, 1, level: 1)).to eq("Avant, Ivy portfolio, la seule à compter au moins cinq ans de cours, avait fait à peu près aussi bien.")
        expect(count("before", 1, 4)).to eq("Avant, 1 des 4 qui ont au moins cinq ans de cours avait fait mieux.")
        expect(count("before", 4, 4)).to eq("Avant, les 4 qui ont au moins cinq ans de cours avaient toutes fait mieux.")
      end
    end
  end

  it "names the only strategy measured from the page's rows" do
    page = instance_double(Arena::SinceTheBookPage, measured_since: [Arena::SinceTheBookPage::Row.new(book: Arena::Book.find("book_ninety_ten"), split: nil)],
                                                    measured_before: [])
    allow(page).to receive(:since_count).and_return(0)

    expect(CGI.unescapeHTML(helper.arena_since_the_book_answer(page))).to include("Buffett's 90/10, the only one of these famous strategies")
  end

  it "says only what happened since the texts while none has five years of prices before its own" do
    rows = %w[ivy swensen].map { |id| Arena::SinceTheBookPage::Row.new(book: Arena::Book.find("book_#{id}"), split: nil) }
    page = instance_double(Arena::SinceTheBookPage, measured_since: rows, measured_before: [])
    allow(page).to receive(:since_count).and_return(0)

    expect(helper.arena_since_the_book_answer(page))
      .to eq("Since the book, letter or article that made each one known, none of these 2 famous strategies has done better than the S&P 500.")
  end

  describe "#arena_book_mixes" do
    def page(**ids)
      rows = %i[ahead level behind].index_with do |verdict|
        ids.fetch(verdict, []).map { |id| Arena::SinceTheBookPage::Row.new(book: Arena::Book.find("book_#{id}"), split: nil) }
      end
      instance_double(Arena::SinceTheBookPage).tap { |double| allow(double).to receive(:beside_mix) { |verdict| rows.fetch(verdict) } }
    end

    def mixes(**) = CGI.unescapeHTML(helper.arena_book_mixes(page(**)))

    it "says nothing while no strategy is set beside a mix" do
      expect(helper.arena_book_mixes(page)).to be_nil
    end

    it "credits first those that did better than their mix, one or several", :aggregate_failures do
      expect(mixes(ahead: %w[permanent], behind: %w[ivy]))
        .to eq("Since then, one did better than a plain mix of the S&P 500 and cash that fell as much: Permanent portfolio.")
      expect(mixes(ahead: %w[permanent swensen]))
        .to eq("Since then, 2 did better than a plain mix of the S&P 500 and cash that fell as much: Permanent portfolio and Swensen's portfolio.")
    end

    it "says none did, then names those about level", :aggregate_failures do
      expect(mixes(behind: %w[ivy]))
        .to eq("Since then, none did better than a plain mix of the S&P 500 and cash that fell as much.")
      expect(mixes(level: %w[ivy], behind: %w[swensen]))
        .to eq("Since then, none did better than a plain mix of the S&P 500 and cash that fell as much. One did about as well as such a mix: Ivy portfolio.")
      expect(mixes(ahead: %w[permanent], level: %w[ivy swensen]))
        .to end_with("Permanent portfolio. 2 did about as well as such a mix: Ivy portfolio and Swensen's portfolio.")
    end
  end

  it "gives a dash where there is no part since the text, or no mix beside it", :aggregate_failures do
    without_mix = Arena::BookSplit::Part.new(**Arena::BookSplit::Part.members.index_with(nil))

    expect([helper.arena_book_mix_cell(nil), helper.arena_book_mix_cell(without_mix), helper.arena_book_falls(nil)]).to eq(%w[— — —])
    expect([helper.arena_book_mix_sentence(nil), helper.arena_book_mix_sentence(without_mix)]).to eq([nil, nil])
  end

  it "says a part since the text is too recent, in both languages", :aggregate_failures do
    split = instance_double(Arena::BookSplit, too_recent?: true)

    expect(helper.arena_book_since(split)).to include("Too recent to say")
    I18n.with_locale(:fr) { expect(helper.arena_book_missing(:since, split)).to include("Trop récent pour le dire") }
  end

  it "gives a year's return to the tenth of a point, signed, without a minus before nothing", :aggregate_failures do
    expect([helper.arena_book_rate(7.25), helper.arena_book_rate(-0.04), helper.arena_book_rate(-3.96)]).to eq(["+7.3%", "0.0%", "-4.0%"])
    I18n.with_locale(:fr) { expect(helper.arena_book_rate(7.25).squish).to eq("+7,3 %") }
  end

  it "gives a mix's year to the tenth of a point, unsigned" do
    expect(helper.arena_book_share(8.1234)).to eq("8.1%")
  end

  it "describes a chart by its first month, its last close and the day its text came out, for a screen reader", :aggregate_failures do
    rows = [[Date.new(2010, 1, 29), 100.0], [Date.new(2015, 12, 31), 120.0], [Date.new(2026, 6, 30), 61.0]]
    row = Arena::SinceTheBookPage::Row.new(book: Arena::Book.find("book_ivy"), split: nil)
    words = helper.arena_book_chart_words(row, Charts::Lead.new(rows, marked_on: Date.new(2015, 12, 31)))

    expect(words[:label]).to eq("Ivy portfolio against the S&P 500 from January 2010: 39% behind the S&P 500 on June 30, 2026. " \
                                "When its text came out: 20% ahead of the S&P 500.")
    expect(words[:readings].map(&:second).uniq).to eq([0])
  end

  it "reads the chart's line as a lead or a lag on the S&P 500", :aggregate_failures do
    expect([helper.arena_book_lead(112.4), helper.arena_book_lead(61), helper.arena_book_lead(99.6)])
      .to eq(["12% ahead of the S&P 500", "39% behind the S&P 500", "level with the S&P 500"])
    expect([helper.arena_book_level(100), helper.arena_book_level(150), helper.arena_book_level(80)]).to eq(["0%", "+50%", "-20%"])
  end
end
