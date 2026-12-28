# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Support page" do
  { "/support" => ["until the end of the period you paid for", "Within 30 days of your first payment"],
    "/fr/support" => ["jusqu'à la fin de la période payée", "Dans les 30 jours qui suivent votre premier paiement"] }.each do |path, sentences|
    it "says how long a canceled Pro lasts, and how to get the first payment back (#{path})" do
      get path

      expect(response.parsed_body.at_css("main").text.tr("\u00a0", " ").squish).to include(*sentences)
    end
  end
end
