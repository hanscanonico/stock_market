# frozen_string_literal: true

require "rails_helper"

RSpec.describe SignupSource do
  def visit_source(params: {}, referrer: nil, path: "/en/articles/rsi")
    described_class.from_visit(params:, referrer:, host: "vantage-ledger.com", path:)
  end

  context "with UTM parameters" do
    it "takes source, medium and campaign from them" do
      source = visit_source(params: { "utm_source" => "Newsletter", "utm_medium" => "email", "utm_campaign" => "nov" })

      expect(source).to have_attributes(source: "newsletter", medium: "email", campaign: "nov",
                                        landing_path: "/en/articles/rsi")
    end
  end

  context "with a referrer on another site" do
    it "takes the referring host as a referral" do
      source = visit_source(referrer: "https://www.google.com/search?q=rsi")

      expect(source).to have_attributes(source: "google.com", medium: "referral", campaign: nil)
    end
  end

  context "with overlong values" do
    it "keeps the first 100 characters of each", :aggregate_failures do
      long = "a" * 500
      source = visit_source(params: { "utm_source" => long, "utm_medium" => long, "utm_campaign" => long },
                            path: "/#{long}")

      expect(source.to_h.values.map(&:length)).to all(eq(100))
    end
  end

  context "without anything that names a source" do
    it "returns nothing for a referrer on this site, none, or one that is not a URL", :aggregate_failures do
      expect(visit_source(referrer: "https://www.vantage-ledger.com/en/assets")).to be_nil
      expect(visit_source(referrer: "https://vantage-ledger.com/")).to be_nil
      expect(visit_source(referrer: nil)).to be_nil
      expect(visit_source(referrer: "not a url")).to be_nil
      expect(visit_source(referrer: "mailto:foo")).to be_nil
    end

    it "returns nothing for a utm_source that is blank or not a string", :aggregate_failures do
      expect(visit_source(params: { "utm_source" => " " })).to be_nil
      expect(visit_source(params: { "utm_source" => ["newsletter"] })).to be_nil
    end
  end

  context "with a referrer from Google's sign-in page" do
    it "returns nothing, since it is a step of signing in" do
      expect(visit_source(referrer: "https://accounts.google.com/o/oauth2/auth")).to be_nil
    end
  end
end
