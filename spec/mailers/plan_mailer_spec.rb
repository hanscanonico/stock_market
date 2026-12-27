# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanMailer do
  let(:user) { create(:user, locale: locale) }
  let(:locale) { "en" }
  let(:apple) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let(:mail) { described_class.pro_ended(user) }
  let(:bodies) { [Nokogiri::HTML(mail.html_part.decoded).text, mail.text_part.decoded].map(&:squish) }

  # The price alert that is on comes last: the free plan has room for one.
  before do
    create(:price_alert, user: user, asset: apple, price: 350, active: false, paused_by_plan: true)
    create(:indicator_alert, user: user, asset: apple, active: false, paused_by_plan: true)
    create(:indicator_alert, :inactive, user: user, asset: create(:stock, symbol: "NVDA", name: "Nvidia"))
    create(:price_alert, user: user, asset: create(:stock, symbol: "MSFT", name: "Microsoft"))
  end

  it "names what the end of Pro paused, and nothing else", :aggregate_failures do
    expect(mail.to).to eq([user.email])
    expect(mail.subject).to eq("2 alerts are paused: the free plan keeps 1 on")
    expect(bodies).to all(include("which keeps 1 alert on", "Apple Inc. (AAPL)", "rises to $350.00", "RSI (14) crosses above 70",
                                  "Nothing is deleted."))
    expect(bodies.join).not_to include("MSFT", "NVDA")
  end

  it "leads to the alerts and to what Pro adds, for a reader who may have to sign in" do
    expect([mail.html_part.decoded, mail.text_part.decoded]).to all(include("/indicator_alerts?member=true", "/pricing?member=true"))
  end

  context "with an account in French" do
    let(:locale) { "fr" }

    it "is in French", :aggregate_failures do
      expect(mail.subject).to eq("2 alertes sont en pause\u00A0: le plan gratuit en permet 1 à la fois")
      expect(bodies).to all(include("Rien n'est supprimé.", "RSI (14) passe au-dessus de 70"))
      expect(mail.html_part.decoded).to include("/fr/pricing")
    end
  end

  context "with Pro back before it leaves" do
    before { user.update!(plan: :pro) }

    it "isn't sent" do
      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end
end
