# frozen_string_literal: true

require "rails_helper"

RSpec.describe ApplicationMailer do
  let(:asset) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }

  def emails_to(user)
    alert = create(:indicator_alert, :gone_off, user:, asset:)
    screener = create(:saved_screener, :notifying, user:)
    [IndicatorAlertMailer.triggered(user, [alert]),
     SavedScreenerMailer.new_matches(user, [{ screener:, matches: [{ asset:, value: 27.4 }] }]),
     Devise.mailer.confirmation_instructions(user, "token"),
     Devise.mailer.reset_password_instructions(user, "token"),
     Devise.mailer.unlock_instructions(user, "token"),
     Devise.mailer.password_change(user),
     Devise.mailer.email_changed(user, "new@example.com"),
     Devise.mailer.google_connected(user, "google@example.com"),
     Devise.mailer.assistant_connected(user, "Helper")]
  end

  def subjects_for(locale)
    emails_to(create(:user, :pro, locale:)).map(&:subject)
  end

  it "writes every email in the language of the account, whatever language the sender runs in", :aggregate_failures do
    english = I18n.with_locale(:fr) { subjects_for("en") }
    french = subjects_for("fr")

    expect(english[2, 3]).to eq(["Confirm your email address", "Choose a new password", "Unlock your account"])
    expect(french[2, 3])
      .to eq(["Confirmez votre adresse e-mail", "Choisissez un nouveau mot de passe", "Débloquez votre compte"])
    expect(french & english).to be_empty
  end

  it "links to the pages in that language and says which one it is", :aggregate_failures do
    html = emails_to(create(:user, :pro, locale: "fr")).second.html_part.decoded

    expect(html).to include('<html lang="fr">', "/fr/instruments/AAPL")
  end

  it "gives the emails sent again and again a link and a header that stop them", :aggregate_failures do
    stop = "http://example.com/unsubscribe/indicator_alerts/"
    alert, screens, password = emails_to(create(:user, :pro)).values_at(0, 1, 3)

    expect(alert["List-Unsubscribe"].decoded).to start_with("<#{stop}").and(end_with(">"))
    expect(alert["List-Unsubscribe-Post"].decoded).to eq("List-Unsubscribe=One-Click")
    expect([alert.html_part, alert.text_part].map(&:decoded)).to all(include(stop))
    expect(screens["List-Unsubscribe"].decoded).to include("/unsubscribe/saved_screeners/")
    expect(password["List-Unsubscribe"]).to be_nil
    expect(password.body.decoded).not_to include("/unsubscribe/")
  end

  it "lets an email take options by name" do
    mailer = Class.new(described_class) do
      def self.name = "ProbeMailer"
      def greet(user, word:) = mail(to: user.email, subject: "#{word} #{I18n.locale}", body: "")
    end

    expect(mailer.greet(create(:user, locale: "fr"), word: "Salut").subject).to eq("Salut fr")
  end

  it "uses the language of the page for an account that has none yet" do
    expect(I18n.with_locale(:fr) { subjects_for(nil) }).to eq(subjects_for("fr"))
  end

  { "en" => ["Someone asked for a link", "works for 6 hours"],
    "fr" => ["Quelqu'un a demandé un lien", "est valable 6 heures"] }.each do |locale, texts|
    it "says how long a password link works (#{locale})" do
      email = Devise.mailer.reset_password_instructions(create(:user, locale:), "token")

      expect(CGI.unescapeHTML(email.body.decoded.dup.force_encoding("UTF-8")))
        .to include(*texts, "/users/password/edit?reset_password_token=token")
    end
  end
end
