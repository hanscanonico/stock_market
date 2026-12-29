# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The header" do
  def tabs = response.parsed_body.css("#navbar-links a:not(.navbar-link-on-phones)")
  def names(links) = links.map { it.at_css("span").text }

  it "names what the site does first, then what there is to read", :aggregate_failures do
    get "/"
    expect(names(tabs)).to eq(["Test a strategy", "Find stocks", "Alerts", "What-if calculator", "Alpha Arena", "Markets", "Market stats", "Guides", "Pricing"])
    get "/fr"
    expect(names(tabs)).to eq(["Tester une stratégie", "Trouver des actions", "Alertes", "Simulateur", "Alpha Arena", "Marchés", "Bourse en chiffres", "Guides", "Tarifs"])
  end

  {
    "Test a strategy" => %w[/alpha-arena/backtests/new /alpha-arena/examples],
    "Alpha Arena" => %w[/alpha-arena /alpha-arena/results /alpha-arena/claude],
    "Markets" => %w[/instruments], "Market stats" => %w[/market-statistics /stock-market-corrections]
  }.each do |tab, pages|
    it "marks #{tab} on its own pages", :aggregate_failures do
      pages.each do |address|
        get address
        expect(names(response.parsed_body.css("#navbar-links [aria-current=page]"))).to eq([tab]), address
      end
    end
  end

  context "with a signed-in member" do
    before { sign_in create(:user) }

    it "opens the member's own tests, and marks the list on their home page", :aggregate_failures do
      get "/"
      expect(tabs.first["href"]).to eq("/alpha-arena/backtests")
      expect(names(response.parsed_body.css("#navbar-links [aria-current=page]"))).to eq(["Markets"])
    end
  end

  it "opens a tested idea for a visitor, and marks no tab on their home page", :aggregate_failures do
    get "/"
    expect(tabs.first["href"]).to eq("/alpha-arena/examples")
    expect(response.parsed_body.css("#navbar-links [aria-current]")).to be_empty
  end
end
