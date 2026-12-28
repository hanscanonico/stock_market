# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanMailer, "#payment_refused" do
  let(:member) { create(:user, :with_stripe, subscription_status: "past_due", locale: locale) }
  let(:locale) { "en" }
  let(:mail) { described_class.payment_refused(member) }
  let(:bodies) { [mail.html_part.decoded, mail.text_part.decoded] }
  let(:texts) { bodies.map { |body| Nokogiri::HTML(body).text.squish } }

  it "says that Pro stays active, what comes next, and where to pay", :aggregate_failures do
    expect(mail.to).to eq([member.email])
    expect(mail.subject).to eq("Your payment for Pro didn't go through")
    expect(texts).to all(include("Pro stays active for now", "back to the free plan", "open “Manage billing” on your account page"))
    expect(bodies).to all(include("/users/edit#subscription"))
  end

  context "with an account in French" do
    let(:locale) { "fr" }

    it "is in French", :aggregate_failures do
      expect(mail.subject).to eq("Votre paiement pour Pro n'est pas passé")
      expect(texts).to all(include("Pro reste actif pour l'instant", "repassera au plan gratuit"))
    end
  end

  context "with the payment gone through before it leaves" do
    before { member.update!(subscription_status: "active") }

    it "isn't sent" do
      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end
end
