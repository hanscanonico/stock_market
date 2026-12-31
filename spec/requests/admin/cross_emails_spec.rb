# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin emails at the next cross" do
  include ActiveSupport::Testing::TimeHelpers

  let(:index) { create(:index, symbol: "^GSPC") }

  def card(name) = response.parsed_body.at_css("[data-cross-emails='#{name}']").text.strip

  def waiting(email, confirmed_at: Time.current)
    CrossEmail.create!(email: email, asset: index, golden: true, after_date: Date.new(2026, 12, 1), locale: "en",
                       confirmed_at: confirmed_at)
  end

  context "with an admin" do
    before { sign_in create(:user, role: "admin") }

    it "counts the addresses and the accounts they brought, and shows none of them", :aggregate_failures do
      waiting("first@example.com")
      waiting("second@example.com", confirmed_at: nil)
      create(:user, signup_source: CrossEmail::SIGNUP_SOURCE)
      create(:user, signup_source: "direct")
      get admin_cross_emails_path

      expect(%w[waiting unconfirmed accounts].map { card(it) }).to eq(%w[1 1 1])
      expect(response.body).not_to include("first@example.com")
    end

    it "breaks the events down by day, newest first" do
      travel_to(Date.new(2026, 12, 29)) { CrossEmailTally.record("requested") }
      travel_to(Date.new(2026, 12, 30)) { %w[requested confirmed sent].each { CrossEmailTally.record(it) } }
      travel_to(Date.new(2026, 12, 31)) { get admin_cross_emails_path }

      rows = response.parsed_body.css("tbody tr").map { |row| row.css("td").map { |cell| cell.text.strip } }
      expect(rows).to eq([%w[2026-12-30 1 1 0 1 0], %w[2026-12-29 1 0 0 0 0]])
    end
  end

  context "with a signed-in user who is not an admin" do
    it "sends them away" do
      sign_in create(:user)
      get admin_cross_emails_path

      expect(response).to redirect_to(root_path)
    end
  end
end
