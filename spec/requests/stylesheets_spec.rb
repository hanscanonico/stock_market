# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Stylesheets of a page" do
  # The second one has its own layout: how to stop an email, without signing in.
  let(:paths) do
    email = RecurringEmail.new(kind: "indicator_alerts", user: create(:user))
    ["/about", unsubscription_path(kind: email.kind, token: email.token)]
  end

  def sheets(path)
    get path
    response.parsed_body.css("link[rel=stylesheet]").pluck("href")
  end

  it "are apart while the site is worked on" do
    expect(paths.map { |path| sheets(path).size }).to all(be > 50)
  end

  context "with the joined one of production" do
    before do
      production = Rails.root.join("config/environments/production.rb").read
      allow(Rails.configuration.x).to receive(:joined_stylesheet).and_return(production[/joined_stylesheet = "(\w+)"/, 1])
      allow(Rails.application.assets.resolver).to receive(:resolve).and_call_original
      allow(Rails.application.assets.resolver).to receive(:resolve).with("site.css").and_return("/assets/site-12345678.css")
    end

    it "are one" do
      expect(paths.map { |path| sheets(path) }).to all(eq(["/assets/site-12345678.css"]))
    end
  end
end
