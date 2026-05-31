# frozen_string_literal: true

require "rails_helper"

RSpec.describe IndicatorAlertMailer, type: :mailer do
  let(:user)  { create(:user, email: "trader@example.com") }
  let(:asset) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
  let(:alert) { create(:indicator_alert, user: user, asset: asset) }

  let(:triggered_alerts) { [{ alert: alert, value: 72.4 }] }
  let(:mail) { described_class.triggered(user, triggered_alerts) }

  it "sends to the user's email" do
    expect(mail.to).to eq(["trader@example.com"])
  end

  it "sets a subject with the alert count" do
    expect(mail.subject).to include("1")
  end

  describe "HTML body" do
    subject(:html) { mail.html_part.body.decoded }

    it "renders without error" do
      expect { html }.not_to raise_error
    end

    it "includes the asset symbol" do
      expect(html).to include("AAPL")
    end

    it "includes the condition summary" do
      expect(html).to include("RSI")
    end

    it "includes the triggered value" do
      expect(html).to include("72.4")
    end
  end

  describe "text body" do
    subject(:text) { mail.text_part.body.decoded }

    it "renders without error" do
      expect { text }.not_to raise_error
    end

    it "includes the asset symbol" do
      expect(text).to include("AAPL")
    end
  end
end
