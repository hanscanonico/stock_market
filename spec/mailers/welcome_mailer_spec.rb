# frozen_string_literal: true

require "rails_helper"

RSpec.describe WelcomeMailer do
  let(:user) { create(:user) }

  def parts(email) = [email.html_part.body.to_s, email.text_part.body.to_s]

  it "asks for one thing in each email, and stops the series in one click", :aggregate_failures do
    links = { first_alert: "/stock-alerts", watchlist: "/instruments", saved_screen: "/screeners", pro: "/pricing" }
    links.each do |step, path|
      email = described_class.public_send(step, user)

      expect(email.to).to eq([user.email])
      expect(parts(email)).to all(include("http://example.com#{path}", "/unsubscribe/welcome/")), step.to_s
      expect(email["List-Unsubscribe"].value).to include("/unsubscribe/welcome/")
    end
  end

  it "quotes the free plan and the price from where they are set" do
    expect(parts(described_class.pro(user))).to all(include(
      "#{Entitlement::FREE_ACTIVE_ALERTS} active alert", "#{Entitlement::FREE_SAVED_SCREENERS} saved screen",
      "#{Entitlement::FREE_DAILY_SCREENER_SCANS} screens a day", "€#{ProPrice::CURRENT} a month"
    ))
  end

  it "offers the free trial of Pro to those who can still take it, once signed in", :aggregate_failures do
    expect(parts(described_class.pro(user))).to all(include("try it free for 7 days", "/pricing?member=true"))

    user.update!(pro_trial_ends_at: 1.day.ago)
    expect(parts(described_class.pro(user)).join).not_to include("try it free")
  end

  it "writes to a French account in French", :aggregate_failures do
    user.update!(locale: "fr")
    subjects = %i[first_alert watchlist saved_screen pro].map { |step| described_class.public_send(step, user) }

    expect(subjects.map(&:subject)).to eq(["Créez votre première alerte", "Retrouvez vos actions dans vos favoris",
                                           "Trouvez les actions qui remplissent vos conditions", "Ce que Pro ajoute"])
    expect(parts(subjects.last)).to all(include("/fr/pricing", "#{ProPrice::CURRENT}\u00A0€ par mois", "pendant 7 jours"))
  end

  it "sends nothing once the series is stopped" do
    user.update!(welcome_emails_from: nil)

    expect(described_class.watchlist(user).message).to be_a(ActionMailer::Base::NullMail)
  end
end
