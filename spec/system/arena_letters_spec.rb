# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — Claude's letters on a monthly round" do
  include_context "with a Claude monthly round"

  let!(:letter) { create(:arena_letter, round: round, facts: Arena::LetterFacts.new(round, purchases: purchases).to_h) }

  it "writes the figures in the site's sentences, then Claude's own words, marked as its own", :aggregate_failures do
    visit "/alpha-arena/results/month/2026-12-31"
    click_on "Read what each Claude model wrote about this round"

    expect(page).to have_css("h1", text: "Claude's letters for December 2026")
    expect(page).to have_css(".navbar-link.active", text: "Alpha Arena")
    expect(page).to have_css("article h2", text: "Claude Opus 5.6")
    expect(page).to have_css("article > p", text: "Claude Opus returned +7.33% in December 2026, against -0.58% for " \
                                                  "the S&P 500. Its best purchase was Fortinet, Inc.: +$9,514. Its " \
                                                  "worst was Generac Holdings Inc.: -$2,185. Without its best " \
                                                  "purchase, its return would have been -2.19%.")
    within("figure.arena-letter-words") do
      expect(page).to have_css("figcaption", text: "Claude Opus 5.6, in its own words:")
      expect(page).to have_text("Why it bought them. I bought Fortinet for firewall demand")
      expect(page).to have_text("What it got wrong. I was wrong about Generac: the storms never came.")
    end
    expect(page).to have_text("The money is fake, and one round proves nothing.")
  end

  it "says in French that Claude's words are missing, rather than leaving the month out", :aggregate_failures do
    letter.update!(status: "failed", reasons_en: nil, reasons_fr: nil, mistakes_en: nil, mistakes_fr: nil)

    visit "/fr/alpha-arena/letters/2026-12"

    expect(page).to have_css("h1", text: "Les lettres de Claude pour décembre 2026")
    expect(page).to have_text(/Son meilleur achat a été Fortinet, Inc\.[[:space:]]:[[:space:]]\+9[[:space:]]514[[:space:]]\$/)
    expect(page).to have_text("Les mots de Claude Opus 5.6 manquent ce mois-ci.")
    expect(page).to have_no_css("figure.arena-letter-words")
  end

  it "says the words are not written yet, while an outage keeps them waiting" do
    letter.update!(status: "waiting", reasons_en: nil)

    visit "/alpha-arena/letters/2026-12"

    expect(page).to have_text("The words of Claude Opus 5.6 are not written yet.")
  end

  context "on a 320 px screen", :js do
    before { accept_cookie_consent }
    after { clear_emulated_width }

    it "fits the letter to the screen" do
      emulate_width(320)
      visit "/fr/alpha-arena/letters/2026-12"

      expect(page).to have_css("figure.arena-letter-words")
      expect(page_overflow).to eq(0)
    end
  end
end
