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
    expect(mail.subject).to eq("Paused on the free plan: 2 alerts")
    expect(bodies).to all(include("The free plan keeps 1 alert on.", "Apple Inc. (AAPL)", "rises to $350.00", "RSI (14) crosses above 70",
                                  "Nothing is deleted"))
    expect(bodies.join).not_to include("MSFT", "NVDA", "agent")
  end

  it "leads to the alerts and to what Pro adds, for a reader who may have to sign in" do
    expect([mail.html_part.decoded, mail.text_part.decoded]).to all(include("/indicator_alerts?member=true", "/pricing?member=true"))
  end

  context "with Arena agents beyond the plan" do
    before do
      user.update!(plan: :pro)
      create(:arena_agent, :private_agent, user: user, name: "Dip Buyer")
      %w[Nova Rider].each { |name| create(:arena_agent, :private_agent, user: user, name: name, slug: name.downcase, paused_at: 1.hour.ago) }
      user.update!(plan: :free)
    end

    it "names those that no longer trade, with a link to each and to the page where another is chosen", :aggregate_failures do
      expect(mail.subject).to eq("Paused on the free plan: 2 alerts and 2 Arena agents")
      expect(bodies).to all(include("The free plan runs 1 Arena agent.", "Nova", "Rider"))
      expect(bodies.join).not_to include("Dip Buyer")
      expect([mail.html_part.decoded, mail.text_part.decoded])
        .to all(include("/alpha-arena/nova?member=true", "/alpha-arena/rider?member=true", "/alpha-arena/agents"))
    end

    it "leaves out the alerts of a member who has none paused", :aggregate_failures do
      user.alerts_by_kind.each(&:delete_all)

      expect(mail.subject).to eq("Paused on the free plan: 2 Arena agents")
      expect(bodies.join).not_to include("alert")
    end
  end

  context "with an account in French" do
    let(:locale) { "fr" }

    it "is in French", :aggregate_failures do
      create(:arena_agent, :private_agent, user: user, paused_at: 1.hour.ago)

      expect(mail.subject).to eq("En pause au plan gratuit\u00A0: 2 alertes et 1 agent de l'Arena")
      expect(bodies).to all(include("Rien n'est supprimé", "RSI (14) passe au-dessus de 70", "Le plan gratuit fait tourner 1 agent de l'Arena"))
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
