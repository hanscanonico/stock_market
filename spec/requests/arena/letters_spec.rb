# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena letters" do
  include_context "with a Claude monthly round"

  it "shows a month whose Claude words were refused, with the site's sentences", :aggregate_failures do
    create(:arena_letter, round: round, status: "failed", reasons_en: nil, facts: Arena::LetterFacts.new(round, purchases:).to_h)

    get "/alpha-arena/letters/2026-12"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Claude Opus returned +7.33% in December 2026",
                                     "The words of Claude Opus 5.6 are missing this month.")
  end

  it "has no page for a month without letters" do
    get "/alpha-arena/letters/2026-12"

    expect(response).to have_http_status(:not_found)
  end

  it "has no page for a month that does not exist" do
    get "/alpha-arena/letters/2026-13"

    expect(response).to have_http_status(:not_found)
  end

  it "has no link to the letters on a monthly round without them" do
    get "/alpha-arena/results/month/2026-12-31"

    expect(response.body).not_to include("/alpha-arena/letters/")
  end
end
