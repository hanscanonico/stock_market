# frozen_string_literal: true

require "rails_helper"

RSpec.describe "French tool and support pages" do
  let(:html) { response.parsed_body }

  before do
    host! "vantage-ledger.com"
    https!
  end

  def head_href(selector)
    html.at_css(selector)&.[]("href")
  end

  {
    "/screeners" => "/fr/screeners",
    "/movers" => "/fr/movers",
    "/investment_simulations" => "/fr/investment_simulations",
    "/support" => "/fr/support",
    "/articles" => "/fr/articles",
    "/articles/how-to-invest-in-stocks" => "/fr/articles/investir-en-bourse"
  }.each do |english_path, french_path|
    describe "GET #{french_path}" do
      before { get french_path }

      it "renders in French with a self canonical" do
        expect(response).to have_http_status(:ok)
        expect(html.at_css("html")["lang"]).to eq("fr")
        expect(head_href('link[rel="canonical"]')).to eq("https://vantage-ledger.com#{french_path}")
      end

      it "cross-links both language versions with hreflang" do
        expect(head_href('link[rel="alternate"][hreflang="en"]')).to eq("https://vantage-ledger.com#{english_path}")
        expect(head_href('link[rel="alternate"][hreflang="fr"]')).to eq("https://vantage-ledger.com#{french_path}")
        expect(head_href('link[rel="alternate"][hreflang="x-default"]'))
          .to eq("https://vantage-ledger.com#{english_path}")
      end
    end

    describe "GET #{english_path}" do
      context "with a French Accept-Language header" do
        before { get english_path, headers: { "Accept-Language" => "fr" } }

        it "stays in English" do
          expect(html.at_css("html")["lang"]).to eq("en")
        end
      end
    end
  end
end
