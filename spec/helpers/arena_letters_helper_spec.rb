# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaLettersHelper do
  let(:letter) { build(:arena_letter, facts: letter_facts) }

  it "sets the result beside the S&P 500's" do
    expect(CGI.unescapeHTML(helper.arena_letter_summary(letter))).to start_with("Claude Opus returned +6.31% in December 2026, against " \
                                                                                "-0.96% for the S&P 500. Its best purchase was")
  end

  it "leaves the S&P 500 out of the sentence, its return being unknown" do
    letter.facts["figures"].delete("sp500_return")

    expect(CGI.unescapeHTML(helper.arena_letter_summary(letter))).to start_with("Claude Opus returned +6.31% in December 2026. Its best")
  end

  it "says only that the words are missing, whatever kept them out, in English and in French", :aggregate_failures do
    letter.status = "failed"

    expect(helper.arena_letter_missing(letter)).to eq("The words of Claude Opus 5.6 are missing this month.")
    expect(I18n.with_locale(:fr) { helper.arena_letter_missing(letter) })
      .to eq("Les mots de Claude Opus 5.6 manquent ce mois-ci.")
  end
end
