# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The site on a home screen" do
  def manifest(page)
    get page
    read(response.parsed_body.at_css("link[rel=manifest]")["href"])
  end

  def read(address)
    get address
    JSON.parse(response.body, symbolize_names: true)
  end

  it "opens on the markets of the day, in the language it was installed in", :aggregate_failures do
    expect(manifest("/")).to include(name: "VantageLedger", id: "/", scope: "/", lang: "en", display: "standalone",
                                     start_url: "/markets-today?from=home-screen",
                                     shortcuts: [{ name: "Market movers", url: "/movers" }, { name: "All prices", url: "/instruments" }])
    expect(manifest("/fr")).to include(id: "/", lang: "fr", start_url: "/fr/markets-today?from=home-screen",
                                       shortcuts: [{ name: "Hausses et baisses du jour", url: "/fr/movers" }, { name: "Tous les cours", url: "/fr/instruments" }])
    expect(response.media_type).to eq("application/manifest+json")
    expect(response.headers["Cache-Control"]).to eq("max-age=3600, public")
  end

  it "has the icons it names, at their sizes", :aggregate_failures do
    icons = manifest("/").fetch(:icons)
    sizes = icons.map { |icon| Rails.public_path.join(icon[:src][/[^?]+/].delete_prefix("/")).binread(24)[16, 8].unpack("N2").join("x") }

    expect(sizes).to eq(icons.pluck(:sizes))
    expect(icons.pluck(:sizes, :purpose)).to eq([["192x192", nil], ["512x512", nil], %w[512x512 maskable]])
  end

  it "takes its language from its path alone", :aggregate_failures do
    %w[?locale=zz ?locale[]=fr ?locale=].each do |query|
      expect(read("/manifest.webmanifest#{query}")).to include(lang: "en")
    end
  end

  it "leaves a spec's sign-in to the next page", :aggregate_failures do
    sign_in create(:user)

    %w[/manifest.webmanifest /fr/manifest.webmanifest].each { |address| open_session.get(address) }
    get "/watchlist"

    expect(response).to have_http_status(:ok)
  end

  it "keeps the page it opens on under its own address for search engines" do
    get "/markets-today?from=home-screen"

    expect(response.parsed_body.at_css("link[rel=canonical]")["href"]).to end_with("/markets-today")
  end
end
