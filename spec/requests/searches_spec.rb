# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The search of the header" do
  before do
    create(:stock, symbol: "NVDA", name: "NVIDIA Corporation")
    create(:stock, symbol: "BAC", name: "Bank of America Corporation")
    create(:stock, symbol: "BNY", name: "Bank of New York Mellon Corporation")
  end

  def suggestions(path)
    get path, headers: { "Turbo-Frame" => "quick_search" }
    response.parsed_body.css("turbo-frame#quick_search a").to_h { |link| [link["href"], link.text.squish] }
  end

  it "opens the page of the asset asked for, in the language of the page", :aggregate_failures do
    get "/search?q=nvidia"
    expect(response).to redirect_to("/instruments/NVDA")

    get "/fr/search?q=nvda"
    expect(response).to redirect_to("/fr/instruments/NVDA")
  end

  it "opens the list for several, for none and for an empty search", :aggregate_failures do
    get "/search?q=bank"
    expect(response).to redirect_to("/instruments?search=bank")

    get "/search?q=qwerty"
    expect(response).to redirect_to("/instruments?search=qwerty")

    ["/search", "/search?q=%20", "/search?q[]=bank"].each do |path|
      get path
      expect(response).to redirect_to("/instruments")
    end
  end

  it "suggests while someone types", :aggregate_failures do
    expect(suggestions("/search?q=bank")).to eq("/instruments/BAC" => "Bank of America Corporation Stock BAC",
                                                "/instruments/BNY" => "Bank of New York Mellon Corporation Stock BNY")
    expect(suggestions("/fr/search?q=nvi")).to eq("/fr/instruments/NVDA" => "NVIDIA Corporation Action NVDA")
  end

  it "leads to the whole list once there are more than it shows" do
    6.times { |i| create(:stock, symbol: "BNK#{i}", name: "Bank number #{i}") }

    expect(suggestions("/search?q=bank").to_a.last).to eq(["/instruments?search=bank", "See all 8 results for “bank”"])
  end

  it "says what it found, and what it did not", :aggregate_failures do
    get "/search?q=nvidea", headers: { "Turbo-Frame" => "quick_search" }
    expect(response.body).to include("Did you mean", 'data-status="1 suggestion"')

    get "/search?q=qwerty", headers: { "Turbo-Frame" => "quick_search" }
    expect(response.body).to include("Nothing matches “qwerty”")
    expect(response.body).not_to include("Did you mean")
    expect(response.parsed_body.css("[role=listbox]")).to be_empty
  end

  it "keeps out of search engines", :aggregate_failures do
    get "/search?q=nvidia"
    expect(response.headers["X-Robots-Tag"]).to eq("noindex")

    get "/robots.txt"
    expect(response.body.scan(/^Disallow: (.+)$/).flatten).to include(search_path, search_path(locale: :fr))
  end
end
