# frozen_string_literal: true

require "rails_helper"

# Scanners and old links send any shape of value: a page may refuse one, but must never fail on it.
RSpec.describe "Odd parameters" do
  shapes = { "a list" => "%s[]=x", "a hash" => "%s[a]=x", "nothing" => "%s=", "a word" => "%s=zz%%27",
             "a huge number" => "%s=99999999999999999999999" }
  elsewhere = %r{\A(?:rails/|devise|users/omniauth|doorkeeper|active_storage|action_|turbo/)}
  path_values = { symbol: "AAPL", pair: "AAPL-vs-MSFT", year: "2024", month: "03", day: "05" }

  pages = Rails.application.routes.routes.select do |route|
    route.verb.include?("GET") && route.defaults[:controller]&.!~(elsewhere)
  end
  pages = pages.uniq { |route| route.defaults.values_at(:controller, :action) }

  # The parameters that a page can read: those its controller names, and the classes of the app it calls.
  def self.read_by(controller)
    source = Rails.root.join("app/controllers/#{controller}_controller.rb")
    return [] unless source.exist?

    called = source.read.scan(/[A-Z]\w+(?:::[A-Z]\w+)*/).uniq.map(&:underscore)
    files = [source, *called.flat_map { |name| Rails.root.glob("app/{controllers/concerns,presenters,services,models}/#{name}.rb") }]
    files.flat_map { |file| file.read.scan(/params(?:\[|\.(?:fetch|dig|expect|permit|require)\()\s*:(\w+)/) }.flatten.uniq
  end

  def failure_of(address)
    get address
    "answers #{response.status}" if response.server_error?
  rescue StandardError => e
    "#{e.class}: #{e.message.truncate(80)}"
  end

  before do
    %w[AAPL MSFT].each { |symbol| create(:stock_value, asset: create(:stock, symbol: symbol), date: Date.yesterday) }
    sign_in create(:user, :pro, role: :admin)
  end

  it "are found in the code" do
    expect(self.class.read_by("live_quotes")).to include("symbols", "period")
  end

  pages.group_by { |route| route.defaults[:controller] }.each do |controller, routes|
    names = read_by(controller)
    next if names.empty?

    it "never fail a page of #{controller}" do
      failures = routes.flat_map do |route|
        parts = route.required_parts
        path = route.format(parts.index_with { |part| path_values.fetch(part, "1") })
        (names - parts.map(&:to_s)).product(shapes.values).filter_map do |name, shape|
          address = "#{path}?#{format(shape, name)}"
          failure_of(address)&.then { |failure| "#{address} #{failure}" }
        end
      end

      expect(failures).to be_empty
    end
  end
end
