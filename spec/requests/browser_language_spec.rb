# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Browser language on a page without a language in its address" do
  {
    "fr-FR,fr;q=0.9,en;q=0.8" => "fr",
    "FR" => "fr",
    "de-DE, fr-CH;q=0.8, en;q=0.6" => "fr",
    "de-FR,en;q=0.9" => "en",
    "en-FR,fr;q=0.9" => "en",
    "frr,en;q=0.9" => "en",
    "de-DE,de;q=0.9" => "en",
    "*" => "en",
    "" => "en"
  }.each do |header, language|
    it "answers #{header.inspect} in #{language}" do
      get about_path, headers: { "Accept-Language" => header }

      expect(response.parsed_body.at_css("html")["lang"]).to eq(language)
    end
  end
end
