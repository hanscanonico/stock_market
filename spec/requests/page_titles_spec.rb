# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Static page titles" do
  {
    ["/about", "en"] => "About | VantageLedger",
    ["/privacy", "en"] => "Privacy policy | VantageLedger",
    ["/support", "en"] => "Support | VantageLedger",
    ["/fr/support", "fr"] => "Support | VantageLedger",
    ["/about", "fr"] => "À propos | VantageLedger",
    ["/privacy", "fr"] => "Politique de confidentialité | VantageLedger"
  }.each do |(path, language), title|
    it "names the brand once on #{path} in #{language}" do
      get path, headers: { "Accept-Language" => language }

      expect(response.body).to include("<title>#{title}</title>")
    end
  end
end
