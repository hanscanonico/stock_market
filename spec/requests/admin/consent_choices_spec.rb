# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin consent choices", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  def rate
    Nokogiri::HTML(response.body).at_css("[data-consent-rate]").text.strip
  end

  context "with an admin" do
    before { sign_in create(:user, role: "admin") }

    it "shows the share of choices that were acceptances" do
      3.times { ConsentTally.record("accepted") }
      ConsentTally.record("refused")

      get admin_consent_choices_path

      expect(rate).to eq("75%")
    end

    it "shows no rate before anyone has chosen" do
      get admin_consent_choices_path

      expect(rate).to eq(I18n.t("admin.consent_choices.index.no_rate"))
    end

    it "breaks the counts down by day", :aggregate_failures do
      travel_to(Date.new(2026, 11, 27)) { ConsentTally.record("refused") }
      travel_to(Date.new(2026, 11, 28)) { 2.times { ConsentTally.record("accepted") } }

      travel_to(Date.new(2026, 11, 29)) { get admin_consent_choices_path }

      rows = Nokogiri::HTML(response.body).css("tbody tr").map { |row| row.css("td").map { |cell| cell.text.strip } }
      expect(rows).to eq([%w[2026-11-28 2 0 100%], %w[2026-11-27 0 1 0%]])
    end
  end

  context "with a signed-in user who is not an admin" do
    it "sends them away" do
      sign_in create(:user)

      get admin_consent_choices_path

      expect(response).to redirect_to(root_path)
    end
  end
end
